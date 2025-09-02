from django.db import migrations, connection


def enable_postgis(apps, schema_editor):
    """
    Attempt to enable PostGIS only if we're on PostgreSQL and the extension is available.
    On systems without PostGIS installed (e.g., stock local Postgres), skip silently.
    """
    if connection.vendor != 'postgresql':
        return
    try:
        with connection.cursor() as cursor:
            # Is the extension available on this server?
            cursor.execute("SELECT 1 FROM pg_available_extensions WHERE name = 'postgis'")
            available = cursor.fetchone() is not None
            if available:
                schema_editor.execute('CREATE EXTENSION IF NOT EXISTS postgis;')
            # If not available, skip without error.
    except Exception:
        # Any errors (e.g., permission or missing extension catalog) -> skip.
        pass


class Migration(migrations.Migration):
    dependencies = [
        ('api', '0001_initial'),
    ]

    operations = [
        migrations.RunPython(enable_postgis, migrations.RunPython.noop),
    ]
