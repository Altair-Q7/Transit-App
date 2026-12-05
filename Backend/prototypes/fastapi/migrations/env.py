from alembic import context
from app.db import engine, Base
from app import models, tracking

def include_object(obj,name,type_,reflected,compare_to):
    # PostGIS extension tables belong to the extension, never to application migrations.
    return not (type_=='table' and reflected and compare_to is None)

def run():
    with engine.connect() as connection:
        context.configure(connection=connection,target_metadata=Base.metadata,compare_type=True,include_object=include_object)
        with context.begin_transaction():context.run_migrations()
run()
