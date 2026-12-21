"""Emisor de los documentos de Gaceta."""
import uuid


PDF = ('documento.pdf', b'%PDF-1.4\n1 0 obj\n<< /Type /Catalog >>\nendobj\n%%EOF\n', 'application/pdf')


def _unit(client, headers, name='Alcaldía'):
    return client.post(
        '/api/admin/organizational-units',
        json={'name': name, 'description': None, 'display_order': 0, 'is_active': True},
        headers=headers,
    ).json()


def _category(client, headers, name='Ordenanzas'):
    return client.post(
        '/api/admin/gaceta/categories',
        json={'name': name, 'description': None, 'sort_order': 0, 'is_active': True},
        headers=headers,
    ).json()


def _create_document(client, headers, category_id, **extra):
    data = {
        'category_id': str(category_id),
        'number': 'GAC-001',
        'title': 'Documento con emisor',
        'published_at': '2026-01-01',
        'is_published': 'false',
    }
    data.update(extra)
    return client.post('/api/admin/gaceta', headers=headers, data=data, files={'pdf': PDF})


def test_create_document_with_organizational_unit_emitter(client, admin_headers):
    unit = _unit(client, admin_headers)
    category = _category(client, admin_headers)

    response = _create_document(
        client, admin_headers, category['id'], emitter_unit_id=str(unit['id']))
    assert response.status_code == 200, response.text
    emitter = response.json()['emitter']
    assert emitter['unit_id'] == unit['id']
    assert emitter['name'] == 'Alcaldía'


def test_create_document_with_free_text_emitter(client, admin_headers):
    category = _category(client, admin_headers, 'Reglamentos')

    response = _create_document(
        client, admin_headers, category['id'], emitter_label='Concejo Municipal')
    assert response.status_code == 200, response.text
    emitter = response.json()['emitter']
    assert emitter['unit_id'] is None
    assert emitter['name'] == 'Concejo Municipal'


def test_create_document_without_emitter_is_allowed(client, admin_headers):
    category = _category(client, admin_headers, 'Resoluciones')

    response = _create_document(client, admin_headers, category['id'])
    assert response.status_code == 200, response.text
    assert response.json()['emitter'] is None


def test_create_document_rejects_unknown_emitter_unit(client, admin_headers):
    category = _category(client, admin_headers, 'Convocatorias')

    response = _create_document(
        client, admin_headers, category['id'], emitter_unit_id=str(uuid.uuid4()))
    assert response.status_code == 422, response.text


def test_edit_document_changes_emitter(client, admin_headers):
    unit = _unit(client, admin_headers, 'Secretaría de Hacienda')
    category = _category(client, admin_headers, 'Editables')

    created = _create_document(client, admin_headers, category['id']).json()

    updated = client.put(
        f"/api/admin/gaceta/{created['id']}",
        headers=admin_headers,
        data={
            'category_id': str(category['id']),
            'number': 'GAC-001',
            'title': 'Documento editado',
            'published_at': '2026-01-02',
            'is_published': 'false',
            'emitter_unit_id': str(unit['id']),
        },
    )
    assert updated.status_code == 200, updated.text
    assert updated.json()['emitter']['name'] == 'Secretaría de Hacienda'
    assert updated.json()['emitter']['unit_id'] == unit['id']


def test_edit_preserves_omitted_emitter_and_accepts_explicit_clear(client, admin_headers):
    category = _category(client, admin_headers)
    created = _create_document(client, admin_headers, category['id'], emitter_label='Emisor anterior').json()
    url = f"/api/admin/gaceta/{created['id']}"
    data = dict(category_id=category['id'], number='GAC-001', title='Actualizado', published_at='2026-01-02')
    preserved = client.put(url, headers=admin_headers, data=data)
    assert preserved.status_code == 200, preserved.text
    assert preserved.json()['emitter']['name'] == 'Emisor anterior'
    cleared = client.put(url, headers=admin_headers, data={**data, 'clear_emitter': 'true'})
    assert cleared.status_code == 200, cleared.text
    assert cleared.json()['emitter'] is None


def test_create_document_rejects_two_emitters(client, admin_headers):
    category = _category(client, admin_headers)
    unit = _unit(client, admin_headers)
    response = _create_document(client, admin_headers, category['id'], emitter_unit_id=unit['id'], emitter_label='Otro')
    assert response.status_code == 422, response.text


def test_admin_api_returns_emitter(client, admin_headers):
    unit = _unit(client, admin_headers)
    category = _category(client, admin_headers, 'Administración')

    created = _create_document(
        client, admin_headers, category['id'], emitter_unit_id=str(unit['id'])).json()

    detail = client.get(f"/api/admin/gaceta/{created['id']}", headers=admin_headers)
    assert detail.status_code == 200
    assert detail.json()['emitter']['unit_id'] == unit['id']


def test_public_api_returns_emitter(client, admin_headers):
    unit = _unit(client, admin_headers, 'Alcaldía Pública')
    category = _category(client, admin_headers, 'Publicables')

    created = _create_document(
        client, admin_headers, category['id'],
        emitter_unit_id=str(unit['id']), is_published='true').json()

    public = client.get(f"/api/public/gaceta/{created['id']}")
    assert public.status_code == 200
    assert public.json()['emitter']['name'] == 'Alcaldía Pública'
    listing = client.get('/api/public/gaceta')
    assert listing.status_code == 200
    document = next(item for item in listing.json()['items'] if item['id'] == created['id'])
    assert document['emitter'] == public.json()['emitter']


def test_existing_document_without_emitter_still_works(client, admin_headers):
    """Un documento previo a la migración (sin emisor) debe seguir funcionando."""
    category = _category(client, admin_headers, 'Preexistentes')

    created = _create_document(client, admin_headers, category['id']).json()
    assert created['emitter'] is None

    listing = client.get('/api/admin/gaceta', headers=admin_headers)
    assert listing.status_code == 200
    assert any(row['id'] == created['id'] for row in listing.json()['items'])


def test_empty_emitter_strings_are_treated_as_absent(client, admin_headers):
    """Los clientes web envían cadenas vacías cuando el campo no se usa."""
    category = _category(client, admin_headers, 'Cadenas vacias')

    response = _create_document(
        client, admin_headers, category['id'],
        emitter_unit_id='', emitter_label='')
    assert response.status_code == 200, response.text
    assert response.json()['emitter'] is None


def test_invalid_emitter_unit_identifier_is_rejected(client, admin_headers):
    category = _category(client, admin_headers, 'Identificador invalido')

    response = _create_document(
        client, admin_headers, category['id'], emitter_unit_id='no-es-un-uuid')
    assert response.status_code == 422, response.text


def test_emitter_unit_must_exist(client, admin_headers):
    category = _category(client, admin_headers, 'Unidad inexistente')

    response = _create_document(
        client, admin_headers, category['id'], emitter_unit_id=str(uuid.uuid4()))
    assert response.status_code == 422, response.text


def test_emitter_unit_and_label_are_mutually_exclusive(client, admin_headers):
    unit = _unit(client, admin_headers, 'Alcaldía Exclusiva')
    category = _category(client, admin_headers, 'Mutuamente excluyentes')

    response = _create_document(
        client, admin_headers, category['id'],
        emitter_unit_id=str(unit['id']), emitter_label='Concejo Municipal')
    assert response.status_code == 422, response.text


def test_inactive_emitter_is_retained_but_cannot_be_assigned_to_new_document(client, admin_headers):
    unit = _unit(client, admin_headers)
    category = _category(client, admin_headers)
    existing = _create_document(client, admin_headers, category['id'], emitter_unit_id=unit['id']).json()
    response = client.post(f"/api/admin/organizational-units/{unit['id']}/deactivate", headers=admin_headers)
    assert response.status_code == 200
    response = client.put(
        f"/api/admin/gaceta/{existing['id']}",
        headers=admin_headers,
        data=dict(
            category_id=category['id'], number=existing['number'], title='Actualizado',
            published_at='2026-01-02', emitter_unit_id=unit['id'],
        ),
    )
    assert response.status_code == 200, response.text
    assert response.json()['emitter'] == existing['emitter']
    rejected = _create_document(client, admin_headers, category['id'], number='GAC-002', emitter_unit_id=unit['id'])
    assert rejected.status_code == 422, rejected.text
