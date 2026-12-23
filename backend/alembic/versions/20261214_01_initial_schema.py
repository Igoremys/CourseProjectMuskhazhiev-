"""Initial complete audio guide schema

Revision ID: 20261214_01
Revises:
Create Date: 2026-12-14
"""

from alembic import op
import sqlalchemy as sa
from sqlalchemy import inspect
from app.db import Base
from app import models


revision = "20261214_01"
down_revision = None
branch_labels = None
depends_on = None


def upgrade():
    bind = op.get_bind()
    inspector = inspect(bind)
    existing_tables = set(inspector.get_table_names())

    if "routes" in existing_tables:
        route_columns = {column["name"] for column in inspector.get_columns("routes")}
        compatibility_columns = (
            sa.Column("city", sa.String(120), nullable=False, server_default="Ставрополь"),
            sa.Column("version", sa.Integer(), nullable=False, server_default="1"),
            sa.Column("published", sa.Boolean(), nullable=False, server_default=sa.true()),
            sa.Column(
                "updated_at",
                sa.DateTime(),
                nullable=False,
                server_default=sa.text("'1970-01-01 00:00:00'"),
            ),
        )
        for column in compatibility_columns:
            if column.name not in route_columns:
                op.add_column("routes", column)
                if column.name == "updated_at":
                    bind.execute(
                        sa.text(
                            "UPDATE routes SET updated_at = CURRENT_TIMESTAMP "
                            "WHERE updated_at = '1970-01-01 00:00:00'"
                        )
                    )

    Base.metadata.create_all(bind=bind, checkfirst=True)


def downgrade():
    op.drop_table("route_progress")
    op.drop_table("media_assets")
    op.drop_table("stops")
    op.drop_table("routes")
    op.drop_table("users")
