import uuid
from datetime import date

from app.content_routes import slugify, _ensure_unique_slug
from app.models import NewsArticle


def test_slugify_spanish_titles():
    assert slugify('Becas escolares 2026') == 'becas-escolares-2026'


def test_ensure_unique_slug_appends_suffix(db):
    first = NewsArticle(
        title='Demo',
        slug='demo',
        published_at=date.today(),
        is_published=True,
    )
    db.add(first)
    db.commit()
    unique = _ensure_unique_slug(db, NewsArticle, 'demo')
    assert unique == 'demo-2'