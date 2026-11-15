import app.main as main_module
from app.core import rate_limit
from redis.exceptions import ConnectionError


def test_render_readiness_checks_database_and_cache(fleet):
    response = fleet['client'].get('/readyz')
    assert response.status_code == 200
    assert response.json()['status'] == 'ready'


def test_readiness_failure_is_503_without_connection_details(fleet, monkeypatch):
    class UnavailableEngine:
        def connect(self):
            raise RuntimeError('private connection details')
    monkeypatch.setattr(main_module, 'engine', UnavailableEngine())
    response = fleet['client'].get('/readyz')
    assert response.status_code == 503
    assert response.json() == {'status': 'starting', 'service': 'Sarathy'}
    assert 'private' not in response.text


def test_cache_outage_returns_retryable_503_without_bypassing_rate_limits(fleet, monkeypatch):
    class UnavailableCache:
        async def incr(self, key):
            raise ConnectionError('private Redis hostname and credentials')

    monkeypatch.setattr(rate_limit, 'get_redis', lambda: UnavailableCache())
    response = fleet['client'].get('/api/v1/public/stops')
    assert response.status_code == 503
    assert response.headers['Retry-After'] == '5'
    assert 'temporarily unavailable' in response.json()['detail']
    assert 'private' not in response.text
