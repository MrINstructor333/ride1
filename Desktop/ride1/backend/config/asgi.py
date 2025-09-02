import os
from django.core.asgi import get_asgi_application
from channels.routing import ProtocolTypeRouter, URLRouter
from django.urls import path
from api.ws import EchoConsumer, RideConsumer

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'config.settings')

django_asgi_app = get_asgi_application()

application = ProtocolTypeRouter({
    "http": django_asgi_app,
    "websocket": URLRouter([
        path("ws/echo", EchoConsumer.as_asgi()),
    path("ws/ride/<int:ride_id>", RideConsumer.as_asgi()),
    ]),
})
