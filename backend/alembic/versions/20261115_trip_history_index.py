"""Index latest GPS lookup without changing historical data.

Revision ID: 20261115_trip_history
Revises: cf52d3573a5c
"""
from alembic import op
import sqlalchemy as sa

revision = '20261115_trip_history'
down_revision = 'cf52d3573a5c'
branch_labels = None
depends_on = None


def upgrade():
    op.create_index('ix_trip_pings_trip_recorded', 'trip_pings', ['trip_id', 'recorded_at'])
    if op.get_bind().dialect.name in ('postgresql', 'sqlite'):
        for column, name in [('bus_id', 'uq_active_trip_bus'), ('crew_id', 'uq_active_trip_crew')]:
            op.create_index(name, 'trips', [column], unique=True,
                            postgresql_where=sa.text("status = 'ACTIVE'"),
                            sqlite_where=sa.text("status = 'ACTIVE'"))


def downgrade():
    if op.get_bind().dialect.name in ('postgresql', 'sqlite'):
        op.drop_index('uq_active_trip_crew', table_name='trips')
        op.drop_index('uq_active_trip_bus', table_name='trips')
    op.drop_index('ix_trip_pings_trip_recorded', table_name='trip_pings')
