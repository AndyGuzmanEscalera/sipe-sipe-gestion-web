from app.safe_url import normalize_https_url


def test_https_ok():
    assert normalize_https_url('https://consulta.ejemplo.gob.bo/ruta') == 'https://consulta.ejemplo.gob.bo/ruta'


def test_rejects_http():
    assert normalize_https_url('http://example.com') is None


def test_rejects_javascript():
    assert normalize_https_url('javascript:alert(1)') is None


def test_empty():
    assert normalize_https_url('') is None
    assert normalize_https_url(None) is None