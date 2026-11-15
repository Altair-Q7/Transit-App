import pytest
from app.core.config import Settings


def test_production_requires_shared_storage_migrations_and_secret():
    with pytest.raises(RuntimeError, match='memory'):
        Settings(env='production', storage_backend='memory')
    with pytest.raises(RuntimeError, match='SECRET_KEY'):
        Settings(env='production', storage_backend='redis', auto_create_tables=False, secret_key='short')
    with pytest.raises(RuntimeError, match='AUTO_CREATE_TABLES'):
        Settings(env='production', storage_backend='redis', secret_key='x' * 64, auto_create_tables=True)


def test_render_database_urls_select_psycopg():
    assert Settings(database_url='postgres://user:pw@host/database').database_url == 'postgresql+psycopg://user:pw@host/database'
    assert Settings(database_url='postgresql://user:pw@host/database').database_url == 'postgresql+psycopg://user:pw@host/database'


def test_demo_mode_is_explicit_and_production_cannot_seed_accounts():
    with pytest.raises(RuntimeError, match='DEMO_ACCOUNT_PASSWORD'):
        Settings(enable_demo_accounts=True)
    with pytest.raises(RuntimeError, match='ENABLE_DEMO_ACCOUNTS'):
        Settings(env='production', storage_backend='redis', auto_create_tables=False,
                 secret_key='x' * 64, database_url='postgres://user:pw@host/database',
                 enable_demo_accounts=True, demo_account_password='sample-password')
    configured = Settings(env='demo', storage_backend='redis', auto_create_tables=False,
                          secret_key='x' * 64, database_url='postgres://user:pw@host/database',
                          enable_demo_accounts=True, demo_account_password='sample-password')
    assert configured.demo_mode and configured.is_production
