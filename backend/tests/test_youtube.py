import pytest

from app.youtube import extract_youtube_video_id, normalize_youtube_url


def test_extract_watch_url():
    assert extract_youtube_video_id('https://www.youtube.com/watch?v=dQw4w9WgXcQ') == 'dQw4w9WgXcQ'


def test_extract_short_url():
    assert extract_youtube_video_id('https://youtu.be/dQw4w9WgXcQ') == 'dQw4w9WgXcQ'


def test_reject_invalid_host():
    assert extract_youtube_video_id('https://evil.example/watch?v=dQw4w9WgXcQ') is None


def test_normalize():
    assert normalize_youtube_url('https://youtu.be/dQw4w9WgXcQ') == 'https://www.youtube.com/watch?v=dQw4w9WgXcQ'


def test_normalize_invalid():
    with pytest.raises(ValueError):
        normalize_youtube_url('https://not-youtube.com/foo')