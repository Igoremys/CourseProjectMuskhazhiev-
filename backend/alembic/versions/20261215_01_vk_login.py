"""Add VK ID account fields and short-lived OAuth flows.

Revision ID: 20261215_01
Revises: 20261214_01
"""

from alembic import op
import sqlalchemy as sa
from sqlalchemy import inspect


revision = "20261215_01"
down_revision = "20261214_01"
branch_labels = None
depends_on = None


def upgrade():
    bind = op.get_bind()
    inspector = inspect(bind)
    user_columns = {column["name"] for column in inspector.get_columns("users")}
    columns = (
        sa.Column(
            "auth_provider",
            sa.String(length=20),
            nullable=False,
            server_default="password",
        ),
        sa.Column("vk_subject", sa.String(length=100)),
        sa.Column("display_name", sa.String(length=200)),
    )
    for column in columns:
        if column.name not in user_columns:
            op.add_column("users", column)

    inspector = inspect(bind)
    has_unique_vk_subject = any(
        set(constraint["column_names"]) == {"vk_subject"}
        for constraint in inspector.get_unique_constraints("users")
    ) or any(
        index["unique"] and index["column_names"] == ["vk_subject"]
        for index in inspector.get_indexes("users")
    )
    if not has_unique_vk_subject:
        op.create_index("ix_users_vk_subject", "users", ["vk_subject"], unique=True)

    if "vk_login_flows" not in inspector.get_table_names():
        op.create_table(
            "vk_login_flows",
            sa.Column("id", sa.String(length=100), primary_key=True),
            sa.Column("state", sa.String(length=100), nullable=False, unique=True),
            sa.Column("code_verifier", sa.String(length=128), nullable=False),
            sa.Column(
                "status", sa.String(length=20), nullable=False, server_default="pending"
            ),
            sa.Column("error_message", sa.String(length=200)),
            sa.Column("user_id", sa.String(), sa.ForeignKey("users.id")),
            sa.Column("expires_at", sa.DateTime(), nullable=False),
        )


def downgrade():
    op.drop_table("vk_login_flows")
    op.drop_index("ix_users_vk_subject", table_name="users")
    op.drop_column("users", "display_name")
    op.drop_column("users", "vk_subject")
    op.drop_column("users", "auth_provider")
