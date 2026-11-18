"""Unidades organizacionales: CRUD, permisos, orden y exposición pública."""
import uuid


def _create_unit(client, headers, name='Alcaldía', **extra):
    body = {'name': name, 'description': None, 'display_order': 0, 'is_active': True}
    body.update(extra)
    return client.post('/api/admin/organizational-units', json=body, headers=headers)


def test_create_and_read_unit(client, admin_headers):
    response = _create_unit(client, admin_headers, name='Secretaría de Gobierno')
    assert response.status_code == 200, response.text
    created = response.json()
    assert created['name'] == 'Secretaría de Gobierno'
    assert created['is_active'] is True

    listing = client.get('/api/admin/organizational-units', headers=admin_headers)
    assert listing.status_code == 200
    assert any(row['id'] == created['id'] for row in listing.json())


def test_update_unit(client, admin_headers):
    created = _create_unit(client, admin_headers, name='Unidad de Comunicación').json()

    response = client.put(
        f"/api/admin/organizational-units/{created['id']}",
        json={'name': 'Unidad de Comunicación', 'description': 'Prensa y redes', 'display_order': 3, 'is_active': True},
        headers=admin_headers,
    )
    assert response.status_code == 200, response.text
    assert response.json()['description'] == 'Prensa y redes'
    assert response.json()['display_order'] == 3


def test_duplicate_unit_name_is_rejected(client, admin_headers):
    _create_unit(client, admin_headers, name='Unidad de Sistemas e Informática')
    response = _create_unit(client, admin_headers, name='Unidad de Sistemas e Informática')
    assert response.status_code == 409, response.text


def test_reorder_units(client, admin_headers):
    first = _create_unit(client, admin_headers, name='Orden Uno').json()
    second = _create_unit(client, admin_headers, name='Orden Dos').json()

    response = client.put(
        '/api/admin/organizational-units/reorder',
        json={'items': [
            {'id': second['id'], 'display_order': 0},
            {'id': first['id'], 'display_order': 1},
        ]},
        headers=admin_headers,
    )
    assert response.status_code == 200, response.text
    ordered = response.json()
    assert [row['id'] for row in ordered][:2] == [second['id'], first['id']]


def test_activate_and_deactivate_unit(client, admin_headers):
    created = _create_unit(client, admin_headers, name='Temporal').json()

    deactivated = client.post(
        f"/api/admin/organizational-units/{created['id']}/deactivate", headers=admin_headers)
    assert deactivated.status_code == 200, deactivated.text
    assert deactivated.json()['is_active'] is False

    reactivated = client.post(
        f"/api/admin/organizational-units/{created['id']}/activate", headers=admin_headers)
    assert reactivated.status_code == 200
    assert reactivated.json()['is_active'] is True


def test_public_endpoint_returns_only_active_units_ordered(client, admin_headers):
    active = _create_unit(client, admin_headers, name='Activa Uno', display_order=1).json()
    active_two = _create_unit(client, admin_headers, name='Activa Dos', display_order=0).json()
    inactive = _create_unit(client, admin_headers, name='Inactiva', display_order=2).json()
    client.post(f"/api/admin/organizational-units/{inactive['id']}/deactivate", headers=admin_headers)

    response = client.get('/api/public/organizational-units')
    assert response.status_code == 200
    ids = [row['id'] for row in response.json()]
    assert inactive['id'] not in ids
    assert ids.index(active_two['id']) < ids.index(active['id'])


def test_units_require_permission_to_list(client, plain_headers):
    assert client.get('/api/admin/organizational-units', headers=plain_headers).status_code == 403


def test_units_require_permission_to_create(client, plain_headers):
    response = _create_unit(client, plain_headers, name='No permitted')
    assert response.status_code == 403


def test_units_require_authentication(client):
    assert client.get('/api/admin/organizational-units').status_code == 401


def test_editor_can_manage_units(client, editor_headers):
    response = _create_unit(client, editor_headers, name='Unidad Editorial')
    assert response.status_code == 200, response.text


def test_unknown_unit_returns_404(client, admin_headers):
    response = client.put(
        f'/api/admin/organizational-units/{uuid.uuid4()}',
        json={'name': 'X', 'description': None, 'display_order': 0, 'is_active': True},
        headers=admin_headers,
    )
    assert response.status_code == 404
