"""Ciclo de vida de la sesión: access token, refresh, expiración y logout."""
import time
import uuid
from datetime import datetime, timedelta, timezone

import jwt
import pytest

from app.core.config import get_settings
from app.core.security import (
    create_access_token,
    decode_access_token,
    generate_refresh_token,
    hash_refresh_token,
    verify_password,
)


def test_access_token_is_usable_immediately():
    token, _ = create_access_token(uuid.uuid4())
    payload = decode_access_token(token)
    assert payload['typ'] == 'access'
    assert payload['sub']
    assert payload['exp'] > payload['iat']


def test_access_token_ttl_is_expressed_in_minutes():
    settings = get_settings()
    assert settings.access_token_ttl_minutes >= 1
    token, expires_in = create_access_token(uuid.uuid4())
    payload = jwt.decode(token, options={'verify_signature': False})
    lifetime = payload['exp'] - payload['iat']
    assert lifetime == settings.access_token_ttl_minutes * 60
    assert expires_in == settings.access_token_ttl_minutes * 60
    assert lifetime >= 60, 'el access token debe durar al menos un minuto'


def test_access_token_stays_valid_after_a_few_seconds():
    token, _ = create_access_token(uuid.uuid4())
    time.sleep(2)
    payload = decode_access_token(token)
    assert payload['typ'] == 'access'


def test_access_token_uses_utc_epoch_seconds():
    token, _ = create_access_token(uuid.uuid4())
    payload = jwt.decode(token, options={'verify_signature': False})
    now = int(datetime.now(timezone.utc).timestamp())
    assert abs(payload['iat'] - now) <= 5
    assert payload['exp'] > payload['iat']


def test_expired_access_token_is_rejected():
    settings = get_settings()
    token, _ = create_access_token(uuid.uuid4())
    payload = jwt.decode(token, options={'verify_signature': False})
    expired = dict(payload)
    expired['exp'] = int(datetime.now(timezone.utc).timestamp()) - 10
    expired_token = jwt.encode(
        expired, settings.jwt_access_secret, algorithm='HS256')
    with pytest.raises(ValueError):
        decode_access_token(expired_token)


def test_token_signed_with_another_secret_is_rejected():
    settings = get_settings()
    now = datetime.now(timezone.utc)
    forged = jwt.encode(
        {
            'sub': str(uuid.uuid4()),
            'typ': 'access',
            'iat': int(now.timestamp()),
            'exp': int((now + timedelta(minutes=5)).timestamp()),
            'iss': settings.jwt_issuer,
            'aud': settings.jwt_audience,
        },
        'un-secreto-distinto-de-verdad-0123456789',
        algorithm='HS256',
    )
    with pytest.raises(ValueError):
        decode_access_token(forged)


def test_token_with_wrong_audience_is_rejected():
    settings = get_settings()
    now = datetime.now(timezone.utc)
    wrong = jwt.encode(
        {
            'sub': str(uuid.uuid4()),
            'typ': 'access',
            'iat': int(now.timestamp()),
            'exp': int((now + timedelta(minutes=5)).timestamp()),
            'iss': settings.jwt_issuer,
            'aud': 'otro-audience',
        },
        settings.jwt_access_secret,
        algorithm='HS256',
    )
    with pytest.raises(ValueError):
        decode_access_token(wrong)


def test_refresh_token_is_random_and_hashed():
    raw, digest = generate_refresh_token()
    assert raw != digest
    assert hash_refresh_token(raw) == digest
    assert generate_refresh_token()[0] != raw


def test_login_returns_a_usable_access_token(client, db):
    from app.core.security import hash_password
    from app.models import User

    user = User(username='sesion_test', password_hash=hash_password('Sesion-2026!'),
                is_active=True)
    db.add(user)
    db.commit()

    response = client.post('/api/admin/auth/login',
                           json={'username': 'sesion_test', 'password': 'Sesion-2026!'})
    assert response.status_code == 200, response.text
    payload = response.json()
    assert payload['access_token']
    assert payload['expires_in'] >= 60

    me = client.get('/api/admin/auth/me',
                   headers={'Authorization': 'Bearer ' + payload['access_token']})
    assert me.status_code == 200
    assert me.json()['username'] == 'sesion_test'


def test_login_with_wrong_password_is_rejected(client, db):
    from app.core.security import hash_password
    from app.models import User

    db.add(User(username='sesion_mala', password_hash=hash_password('Sesion-2026!'),
                is_active=True))
    db.commit()

    response = client.post('/api/admin/auth/login',
                           json={'username': 'sesion_mala', 'password': 'incorrecta'})
    assert response.status_code == 401
    assert 'Credenciales' in response.json()['detail']


def test_refresh_requires_the_cookie(client, db):
    response = client.post('/api/admin/auth/refresh')
    assert response.status_code == 401


def test_refresh_rotates_the_session(client, db):
    from app.core.security import hash_password
    from app.models import User

    db.add(User(username='sesion_refresh', password_hash=hash_password('Sesion-2026!'),
                is_active=True))
    db.commit()

    login = client.post('/api/admin/auth/login',
                        json={'username': 'sesion_refresh', 'password': 'Sesion-2026!'})
    cookie = login.headers['set-cookie'].split(';')[0]

    refreshed = client.post('/api/admin/auth/refresh',
                            headers={'Cookie': cookie})
    assert refreshed.status_code == 200, refreshed.text
    assert refreshed.json()['access_token']

    # La cookie rotada invalida la anterior: no se puede reutilizar.
    reused = client.post('/api/admin/auth/refresh',
                         headers={'Cookie': cookie})
    assert reused.status_code == 401


def test_logout_revokes_the_session(client, db):
    from app.core.security import hash_password
    from app.models import User

    db.add(User(username='sesion_logout', password_hash=hash_password('Sesion-2026!'),
                is_active=True))
    db.commit()

    login = client.post('/api/admin/auth/login',
                        json={'username': 'sesion_logout', 'password': 'Sesion-2026!'})
    cookie = login.headers['set-cookie'].split(';')[0]

    assert client.post('/api/admin/auth/logout',
                        headers={'Cookie': cookie}).status_code == 204
    after = client.post('/api/admin/auth/refresh', headers={'Cookie': cookie})
    assert after.status_code == 401


def test_deactivated_user_cannot_use_an_existing_token(client, db):
    from app.core.security import hash_password
    from app.models import User

    user = User(username='sesion_inactivo', password_hash=hash_password('Sesion-2026!'),
                is_active=True)
    db.add(user)
    db.commit()

    login = client.post('/api/admin/auth/login',
                        json={'username': 'sesion_inactivo', 'password': 'Sesion-2026!'})
    token = login.json()['access_token']
    assert client.get('/api/admin/auth/me',
                      headers={'Authorization': 'Bearer ' + token}).status_code == 200

    user.is_active = False
    db.commit()

    assert client.get('/api/admin/auth/me',
                      headers={'Authorization': 'Bearer ' + token}).status_code == 401


def test_password_hash_is_not_reversible():
    from app.core.security import hash_password

    hashed = hash_password('Sesion-2026!')
    assert 'Sesion-2026!' not in hashed
    assert verify_password(hashed, 'Sesion-2026!')
    assert not verify_password(hashed, 'otra-contrasena')
