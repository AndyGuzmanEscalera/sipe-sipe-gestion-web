"""Ajustes del sitio: whitelist pública y propagación admin -> público."""
from app.models import SiteSetting


SETTINGS_PAYLOAD = {
    'name': 'Gobierno Autónomo Municipal de Sipe Sipe',
    'shortName': 'GAM Sipe Sipe',
    'motto': 'Valle, memoria y gestión pública',
    'locationLine': 'Cochabamba, Bolivia',
    'email': 'comunicacion@gamsipesipe.gob.bo',
    'supportEmail': 'soporte-interno@gamsipesipe.gob.bo',
    'phone': '+591 4 000 1234',
    'address': 'Plaza 6 de Agosto s/n, Sipe Sipe',
    'hours': 'Lunes a viernes · 08:00–12:00 y 14:00–18:00',
    'copyright': 'Gobierno Autónomo Municipal de Sipe Sipe',
    'edition': 'Edición digital 2026',
    'facebook': 'https://facebook.com/gamsipesipe',
    'instagram': 'https://instagram.com/gamsipesipe',
    'youtube': 'https://youtube.com/@gamsipesipe',
}


def test_public_endpoint_hides_private_and_unrecognized_settings(client, admin_headers, db):
    assert client.put('/api/admin/site-settings', json=SETTINGS_PAYLOAD, headers=admin_headers).status_code == 200
    db.add(SiteSetting(key='futureInternalSetting', value='private-value'))
    db.commit()

    public = client.get('/api/public/site-settings')
    assert public.status_code == 200
    payload = public.json()

    assert 'supportEmail' not in payload
    assert 'futureInternalSetting' not in payload
    assert 'soporte-interno@gamsipesipe.gob.bo' not in str(payload)


def test_public_endpoint_exposes_expected_public_keys(client, admin_headers):
    client.put('/api/admin/site-settings', json=SETTINGS_PAYLOAD, headers=admin_headers)
    payload = client.get('/api/public/site-settings').json()

    expected = {
        'name', 'shortName', 'motto', 'locationLine', 'email', 'phone',
        'address', 'hours', 'copyright', 'edition',
        'facebook', 'instagram', 'youtube',
    }
    assert set(payload.keys()) == expected
    assert payload['hours'] == SETTINGS_PAYLOAD['hours']
    assert payload['address'] == SETTINGS_PAYLOAD['address']
    assert payload['phone'] == SETTINGS_PAYLOAD['phone']
    assert payload['email'] == SETTINGS_PAYLOAD['email']


def test_admin_endpoint_still_returns_support_email(client, admin_headers):
    client.put('/api/admin/site-settings', json=SETTINGS_PAYLOAD, headers=admin_headers)
    payload = client.get('/api/admin/site-settings', headers=admin_headers).json()
    assert payload['supportEmail'] == SETTINGS_PAYLOAD['supportEmail']


def test_admin_change_is_reflected_in_public_endpoint(client, admin_headers):
    client.put('/api/admin/site-settings', json=SETTINGS_PAYLOAD, headers=admin_headers)
    updated = dict(SETTINGS_PAYLOAD)
    updated['hours'] = 'Lunes a viernes · 07:30–13:00'
    response = client.put('/api/admin/site-settings', json=updated, headers=admin_headers)
    assert response.status_code == 200, response.text

    public = client.get('/api/public/site-settings').json()
    assert public['hours'] == 'Lunes a viernes · 07:30–13:00'


def test_settings_require_authentication_to_read_admin(client):
    assert client.get('/api/admin/site-settings').status_code == 401


def test_settings_require_permission_to_write(client, plain_headers):
    response = client.put('/api/admin/site-settings', json=SETTINGS_PAYLOAD, headers=plain_headers)
    assert response.status_code == 403


def test_unknown_setting_key_is_rejected(client, admin_headers):
    payload = dict(SETTINGS_PAYLOAD)
    payload['clave_inventada'] = 'x'
    response = client.put('/api/admin/site-settings', json=payload, headers=admin_headers)
    assert response.status_code == 422
