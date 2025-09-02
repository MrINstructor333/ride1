from rest_framework import serializers
from .models import Driver, DriverLocation, Ride


class DriverLocationOut(serializers.Serializer):
    id = serializers.IntegerField()
    lat = serializers.FloatField()
    lng = serializers.FloatField()
    distance_m = serializers.FloatField()
    rating = serializers.FloatField()


class RideOut(serializers.ModelSerializer):
    driver = serializers.SerializerMethodField()
    eta_min = serializers.FloatField(required=False)

    class Meta:
        model = Ride
        fields = (
            'id', 'status', 'rider', 'driver', 'pickup_lat', 'pickup_lng', 'dest_lat', 'dest_lng',
            'distance_km', 'duration_min', 'fare_total', 'platform_fee', 'paid_cash', 'created_at', 'eta_min'
        )

    def get_driver(self, obj):
        if not obj.driver:
            return None
        loc = getattr(obj.driver, 'location', None)
        return {
            'id': obj.driver.id,
            'external_id': obj.driver.external_id,
            'name': obj.driver.name,
            'rating': obj.driver.rating_avg,
            'per_km': obj.driver.per_km,
            'per_min': obj.driver.per_min,
            'min_fare': obj.driver.min_fare,
            'lat': getattr(loc, 'lat', None),
            'lng': getattr(loc, 'lng', None),
        }
