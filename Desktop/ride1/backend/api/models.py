from django.db import models
from django.utils import timezone


class AdminConfig(models.Model):
    commission_pct = models.FloatField(default=10.0)
    default_radius_m = models.IntegerField(default=50)
    gps_accuracy_max_m = models.IntegerField(default=25)
    min_fare = models.FloatField(default=1.0)
    max_fare = models.FloatField(default=1000.0)


class Driver(models.Model):
    external_id = models.CharField(max_length=64, unique=True)
    phone = models.CharField(max_length=32, blank=True, db_index=True)
    name = models.CharField(max_length=120, blank=True)
    online = models.BooleanField(default=False)
    per_km = models.FloatField(default=1.0)
    per_min = models.FloatField(default=0.2)
    min_fare = models.FloatField(default=2.0)
    rating_avg = models.FloatField(default=5.0)
    rating_count = models.IntegerField(default=0)
    # KYC fields (MVP-level)
    kyc_status = models.CharField(max_length=16, default='pending')  # pending/approved/rejected
    id_number = models.CharField(max_length=64, blank=True)
    license_number = models.CharField(max_length=64, blank=True)
    vehicle_make = models.CharField(max_length=64, blank=True)
    vehicle_model = models.CharField(max_length=64, blank=True)
    vehicle_year = models.IntegerField(null=True, blank=True)
    vehicle_color = models.CharField(max_length=32, blank=True)
    vehicle_reg = models.CharField(max_length=32, blank=True)


class DriverLocation(models.Model):
    driver = models.OneToOneField(Driver, on_delete=models.CASCADE, related_name='location')
    lat = models.FloatField()
    lng = models.FloatField()
    accuracy_m = models.FloatField(default=0)
    heading = models.FloatField(default=0)
    speed = models.FloatField(default=0)
    updated_at = models.DateTimeField(default=timezone.now)


class Ride(models.Model):
    STATUS_CHOICES = [
        ('requested', 'requested'),
        ('offered', 'offered'),
        ('accepted', 'accepted'),
        ('started', 'started'),
        ('ended', 'ended'),
        ('canceled', 'canceled'),
        ('payment_pending', 'payment_pending'),
        ('completed', 'completed'),
    ]
    rider = models.ForeignKey('Rider', null=True, blank=True, on_delete=models.SET_NULL, related_name='rides')
    driver = models.ForeignKey(Driver, null=True, blank=True, on_delete=models.SET_NULL)
    status = models.CharField(max_length=16, choices=STATUS_CHOICES, default='requested')
    pickup_lat = models.FloatField()
    pickup_lng = models.FloatField()
    dest_lat = models.FloatField(null=True, blank=True)
    dest_lng = models.FloatField(null=True, blank=True)
    distance_km = models.FloatField(null=True, blank=True)
    duration_min = models.FloatField(null=True, blank=True)
    fare_total = models.FloatField(null=True, blank=True)
    platform_fee = models.FloatField(null=True, blank=True)
    paid_cash = models.BooleanField(default=False)
    created_at = models.DateTimeField(default=timezone.now)
    updated_at = models.DateTimeField(auto_now=True)


class Rider(models.Model):
    external_id = models.CharField(max_length=64, unique=True)
    phone = models.CharField(max_length=32, db_index=True)
    name = models.CharField(max_length=120, blank=True)
    created_at = models.DateTimeField(default=timezone.now)


class OtpCode(models.Model):
    phone = models.CharField(max_length=32, db_index=True)
    role = models.CharField(max_length=16)  # rider or driver
    code = models.CharField(max_length=6)
    created_at = models.DateTimeField(default=timezone.now)
    expires_at = models.DateTimeField()
    consumed = models.BooleanField(default=False)


class RideOffer(models.Model):
    ride = models.ForeignKey(Ride, on_delete=models.CASCADE, related_name='offers')
    driver = models.ForeignKey(Driver, on_delete=models.CASCADE)
    status = models.CharField(max_length=16, default='pending')  # pending/accepted/declined/expired
    created_at = models.DateTimeField(default=timezone.now)
    expires_at = models.DateTimeField()


class DeviceToken(models.Model):
    role = models.CharField(max_length=16)  # rider or driver
    external_id = models.CharField(max_length=64)
    platform = models.CharField(max_length=16, blank=True)  # android/ios/web
    fcm_token = models.CharField(max_length=512, unique=True)
    created_at = models.DateTimeField(default=timezone.now)
    updated_at = models.DateTimeField(auto_now=True)


class PaymentIntent(models.Model):
    ride = models.ForeignKey(Ride, on_delete=models.CASCADE, related_name='payments')
    method = models.CharField(max_length=32)  # cash, mobile_money, card
    provider = models.CharField(max_length=32, blank=True)  # flutterwave/selcom/etc
    provider_ref = models.CharField(max_length=128, blank=True)
    status = models.CharField(max_length=16, default='initiated')  # initiated/authorized/captured/failed
    amount = models.FloatField(default=0)
    created_at = models.DateTimeField(default=timezone.now)
    updated_at = models.DateTimeField(auto_now=True)


class AuditLog(models.Model):
    at = models.DateTimeField(default=timezone.now)
    actor_role = models.CharField(max_length=16, blank=True)
    actor_id = models.CharField(max_length=64, blank=True)
    action = models.CharField(max_length=64)
    target = models.CharField(max_length=128, blank=True)
    metadata = models.JSONField(default=dict, blank=True)


class DriverRating(models.Model):
    ride = models.ForeignKey(Ride, on_delete=models.CASCADE, related_name='ratings')
    driver = models.ForeignKey(Driver, on_delete=models.CASCADE, related_name='ratings')
    rider = models.ForeignKey(Rider, on_delete=models.CASCADE, related_name='ratings')
    rating = models.IntegerField()  # 1-5 stars
    review = models.TextField(blank=True)
    created_at = models.DateTimeField(default=timezone.now)
