from django.db import connection
from django.http import JsonResponse
from django.views.generic import TemplateView

from banking_system import __version__


class HomeView(TemplateView):
    template_name = 'core/index.html'


def health(request):
    try:
        with connection.cursor() as cursor:
            cursor.execute('SELECT 1')
        db_status = 'up'
    except Exception:
        db_status = 'down'

    ok = db_status == 'up'
    return JsonResponse(
        {
            'status': 'ok' if ok else 'degraded',
            'version': __version__,
            'database': db_status,
        },
        status=200 if ok else 503,
    )
