from logging.config import fileConfig

from alembic import context

from focusblok_api.db import get_engine
from focusblok_api.models import Base

if context.config.config_file_name:
    fileConfig(context.config.config_file_name)

with get_engine().connect() as connection:
    context.configure(connection=connection, target_metadata=Base.metadata, compare_type=True)
    with context.begin_transaction():
        context.run_migrations()
