"""Remove obsolete social-login storage.

Revision ID: 20261215_02
Revises: 20261215_01
"""

from alembic import op
import sqlalchemy as sa
from sqlalchemy import inspect


revision = "20261215_02"
down_revision = "20261215_01"
branch_labels = None
depends_on = None


def upgrade():
    bind = op.get_bind()
    inspector = inspect(bind)

    if "vk_login_flows" in inspector.get_table_names():
        op.drop_table("vk_login_flows")

    inspector = inspect(bind)
    if "ix_users_vk_subject" in {
        index["name"] for index in inspector.get_indexes("users")
    }:
        op.drop_index("ix_users_vk_subject", table_name="users")

    user_columns = {column["name"] for column in inspector.get_columns("users")}
    if "vk_subject" in user_columns:
        with op.batch_alter_table("users") as batch_op:
            batch_op.drop_column("vk_subject")


def downgrade():
    bind = op.get_bind()
    inspector = inspect(bind)
    user_columns = {column["name"] for column in inspector.get_columns("users")}
    if "vk_subject" not in user_columns:
        with op.batch_alter_table("users") as batch_op:
            batch_op.add_column(sa.Column("vk_subject", sa.String(length=100)))
        op.create_index("ix_users_vk_subject", "users", ["vk_subject"], unique=True)

    if "vk_login_flows" not in inspect(bind).get_table_names():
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
