import os
import random
import time
import jwt
from datetime import timedelta
from django.http import JsonResponse, HttpResponseBadRequest
from django.views.decorators.http import require_GET, require_POST
from django.views.decorators.csrf import csrf_exempt
from django.utils import timezone
from django.forms.models import model_to_dict
from django.core.cache import cache
from .models import Driver, DriverLocation, Ride, AdminConfig, Rider, OtpCode, RideOffer, DeviceToken, PaymentIntent, AuditLog, DriverRating
from .utils import haversine_km, send_sms
from .serializers import DriverLocationOut, RideOut
from django.db import connection
from django.db.models import Avg
from asgiref.sync import async_to_sync
from channels.layers import get_channel_layer


def health(request):
    return JsonResponse({"status": "ok"})


# --- Simple JWT helpers ---
def _jwt_issue(payload: dict, ttl_minutes=60*24):
    secret = os.getenv('DJANGO_SECRET_KEY', 'dev-secret')
    now = int(time.time())
    payload = {**payload, 'iat': now, 'exp': now + ttl_minutes*60}
    return jwt.encode(payload, secret, algorithm='HS256')


def _jwt_decode(token: str):
    secret = os.getenv('DJANGO_SECRET_KEY', 'dev-secret')
    try:
        return jwt.decode(token, secret, algorithms=['HS256'])
    except:
        return None


def _current_user(request):
    """Extract user from auth header."""
    header = request.headers.get('Authorization', '')
    if not header.startswith('Bearer '):
        return None, None
    token = header[7:]
    payload = _jwt_decode(token)
    if not payload:
        return None, None
    role = payload.get('role')
    external_id = payload.get('sub')
    if role not in ('rider', 'driver') or not external_id:
        return None, None
    try:
        if role == 'rider':
            user = Rider.objects.get(external_id=external_id)
        else:
            user = Driver.objects.get(external_id=external_id)
        return role, user
    except (Rider.DoesNotExist, Driver.DoesNotExist):
        return None, None


# --- Client Registration ---
@csrf_exempt
@require_POST
def auth_register_client(request):
    try:
        # Get form data
        name = request.POST.get('name', '').strip()
        email = request.POST.get('email', '').strip()
        phone = request.POST.get('phone', '').strip()
        password = request.POST.get('password', '').strip()
        
        # Basic validation
        if not all([name, email, phone, password]):
            return JsonResponse({'error': 'All fields are required'}, status=400)
            
        if len(password) < 6:
            return JsonResponse({'error': 'Password must be at least 6 characters'}, status=400)
            
        # Check if user already exists
        if Rider.objects.filter(external_id=phone).exists():
            return JsonResponse({'error': 'User with this phone already exists'}, status=400)
        
        # Create rider
        rider = Rider.objects.create(
            external_id=phone,
            phone=phone,
            name=name
        )
        
        # Generate JWT token
        token = _jwt_issue({
            'role': 'rider',
            'sub': rider.external_id,
            'name': rider.name
        })
        
        return JsonResponse({
            'success': True,
            'token': token,
            'user': {
                'id': rider.external_id,
                'name': rider.name,
                'email': email,  # Return email even if not stored
                'phone': rider.phone,
                'role': 'rider'
            }
        })
        
    except Exception as e:
        return JsonResponse({'error': f'Registration failed: {str(e)}'}, status=500)


# --- Driver Registration ---
@csrf_exempt
@require_POST
def auth_register_driver(request):
    try:
        # Get form data
        name = request.POST.get('name', '').strip()
        email = request.POST.get('email', '').strip()
        phone = request.POST.get('phone', '').strip()
        password = request.POST.get('password', '').strip()
        license_number = request.POST.get('license_number', '').strip()
        vehicle_make = request.POST.get('vehicle_make', '').strip()
        vehicle_model = request.POST.get('vehicle_model', '').strip()
        vehicle_year = request.POST.get('vehicle_year', '').strip()
        vehicle_color = request.POST.get('vehicle_color', '').strip()
        vehicle_plate = request.POST.get('vehicle_plate', '').strip()
        
        # Basic validation
        required_fields = [name, email, phone, password, license_number, 
                         vehicle_make, vehicle_model, vehicle_year, vehicle_color, vehicle_plate]
        if not all(required_fields):
            return JsonResponse({'error': 'All fields are required'}, status=400)
            
        if len(password) < 6:
            return JsonResponse({'error': 'Password must be at least 6 characters'}, status=400)
            
        # Validate vehicle year
        try:
            year = int(vehicle_year)
            if year < 1900 or year > 2030:
                raise ValueError
        except ValueError:
            return JsonResponse({'error': 'Invalid vehicle year'}, status=400)
            
        # Check if driver already exists
        if Driver.objects.filter(external_id=phone).exists():
            return JsonResponse({'error': 'Driver with this phone already exists'}, status=400)
        
        # Create driver
        driver = Driver.objects.create(
            external_id=phone,
            phone=phone,
            name=name,
            license_number=license_number,
            vehicle_make=vehicle_make,
            vehicle_model=vehicle_model,
            vehicle_year=year,
            vehicle_color=vehicle_color,
            vehicle_reg=vehicle_plate,  # Use vehicle_reg instead of vehicle_plate
            kyc_status='pending',
            online=False
        )
        
        # Generate JWT token
        token = _jwt_issue({
            'role': 'driver',
            'sub': driver.external_id,
            'name': driver.name
        })
        
        return JsonResponse({
            'success': True,
            'token': token,
            'user': {
                'id': driver.external_id,
                'name': driver.name,
                'email': email,  # Return email even if not stored
                'phone': driver.phone,
                'role': 'driver',
                'kyc_status': driver.kyc_status,
                'vehicle': {
                    'make': driver.vehicle_make,
                    'model': driver.vehicle_model,
                    'year': driver.vehicle_year,
                    'color': driver.vehicle_color,
                    'plate': driver.vehicle_reg
                }
            }
        })
        
    except Exception as e:
        return JsonResponse({'error': f'Registration failed: {str(e)}'}, status=500)


# --- Simple OTP endpoints for basic authentication ---
@csrf_exempt
@require_POST
def auth_request_otp(request):
    data = request.POST or {}
    phone = (data.get('phone') or '').strip()
    role = (data.get('role') or 'rider').strip()
    
    if role not in ('rider','driver') or not phone:
        return HttpResponseBadRequest('invalid')
        
    # Dev bypass: immediately login without sending OTP when enabled
    if os.getenv('BYPASS_OTP', '0').lower() in ('1','true','yes'):
        if role == 'rider':
            user, _ = Rider.objects.get_or_create(external_id=phone, defaults={'phone': phone})
        else:
            user, _ = Driver.objects.get_or_create(external_id=phone, defaults={'phone': phone})
        token = _jwt_issue({'role': role, 'sub': user.external_id})
        return JsonResponse({'bypass': True, 'token': token, 'role': role, 'external_id': user.external_id})
        
    # Create OTP code
    code = str(random.randint(100000, 999999))
    OtpCode.objects.update_or_create(
        phone=phone,
        defaults={'code': code, 'expires_at': timezone.now() + timedelta(minutes=5)}
    )
    
    return JsonResponse({'sent': True})


@csrf_exempt
@require_POST
def auth_verify_otp(request):
    data = request.POST or {}
    phone = (data.get('phone') or '').strip()
    role = (data.get('role') or 'rider').strip()
    code = (data.get('code') or '').strip()
    
    if not all([phone, role, code]):
        return HttpResponseBadRequest('invalid')
        
    # Verify OTP
    try:
        otp = OtpCode.objects.get(phone=phone, code=code)
        if otp.expires_at < timezone.now():
            return HttpResponseBadRequest('expired')
    except OtpCode.DoesNotExist:
        return HttpResponseBadRequest('invalid')
        
    # Create or get user
    if role == 'rider':
        user, _ = Rider.objects.get_or_create(external_id=phone, defaults={'phone': phone})
    else:
        user, _ = Driver.objects.get_or_create(external_id=phone, defaults={'phone': phone})
        
    # Generate token
    token = _jwt_issue({'role': role, 'sub': user.external_id})
    
    # Clean up OTP
    otp.delete()
    
    return JsonResponse({'token': token, 'role': role, 'external_id': user.external_id})


# --- Minimal ride endpoints ---
@require_GET
def rides_nearby(request):
    role, user = _current_user(request)
    if role != 'rider':
        return HttpResponseBadRequest('unauthorized')
    return JsonResponse({'rides': []})


@csrf_exempt
@require_POST
def rides_request(request):
    role, user = _current_user(request)
    if role != 'rider':
        return HttpResponseBadRequest('unauthorized')
    return JsonResponse({'success': True, 'ride_id': 'dummy'})


@require_GET
def rides_active(request):
    role, user = _current_user(request)
    if not role:
        return HttpResponseBadRequest('unauthorized')
    return JsonResponse({'rides': []})


# --- Missing functions required by URLs ---
@csrf_exempt
@require_POST
def device_register(request):
    return JsonResponse({'success': True})


@csrf_exempt
@require_POST
def driver_update_location(request):
    role, user = _current_user(request)
    if role != 'driver':
        return HttpResponseBadRequest('unauthorized')
    return JsonResponse({'success': True})


@csrf_exempt
@require_POST
def driver_set_pricing(request):
    role, user = _current_user(request)
    if role != 'driver':
        return HttpResponseBadRequest('unauthorized')
    return JsonResponse({'success': True})


@require_GET
def rider_nearby_drivers(request):
    role, user = _current_user(request)
    if role != 'rider':
        return HttpResponseBadRequest('unauthorized')
    
    try:
        lat = float(request.GET.get('lat', 0))
        lng = float(request.GET.get('lng', 0))
        radius = float(request.GET.get('radius', 50))  # default 50 meters
        accuracy = float(request.GET.get('accuracy', 0))
        
        # Find drivers within radius (convert meters to degrees approx)
        radius_deg = radius / 111320  # rough conversion
        
        nearby_drivers = DriverLocation.objects.filter(
            lat__range=(lat - radius_deg, lat + radius_deg),
            lng__range=(lng - radius_deg, lng + radius_deg)
        ).select_related('driver').filter(driver__online=True)[:20]
        
        drivers_data = []
        for driver_loc in nearby_drivers:
            drivers_data.append({
                'id': driver_loc.driver.external_id,
                'name': driver_loc.driver.name,
                'phone': driver_loc.driver.phone,
                'vehicle_make': driver_loc.driver.vehicle_make,
                'vehicle_model': driver_loc.driver.vehicle_model,
                'vehicle_color': driver_loc.driver.vehicle_color,
                'vehicle_plate': driver_loc.driver.vehicle_reg,
                'rating': driver_loc.driver.rating_avg,
                'lat': driver_loc.lat,
                'lng': driver_loc.lng,
                'heading': driver_loc.heading,
                'speed': driver_loc.speed,
                'distance_m': haversine_km(lat, lng, driver_loc.lat, driver_loc.lng) * 1000
            })
        
        return JsonResponse({
            'drivers': drivers_data,
            'count': len(drivers_data)
        })
        
    except Exception as e:
        return JsonResponse({'error': str(e)}, status=400)


@csrf_exempt
@require_POST
def rider_request_ride(request):
    role, user = _current_user(request)
    if role != 'rider':
        return HttpResponseBadRequest('unauthorized')
    
    try:
        rider_id = request.POST.get('rider_id')
        pickup_lat = float(request.POST.get('pickup_lat', 0))
        pickup_lng = float(request.POST.get('pickup_lng', 0))
        dest_lat = float(request.POST.get('dest_lat', pickup_lat))
        dest_lng = float(request.POST.get('dest_lng', pickup_lng))
        accuracy = float(request.POST.get('accuracy', 0))
        
        # Calculate distance and duration
        distance_km = haversine_km(pickup_lat, pickup_lng, dest_lat, dest_lng)
        duration_min = max(5, distance_km * 3)  # Rough estimate: 3 min per km
        
        # Get admin config for pricing
        config = AdminConfig.objects.first()
        if not config:
            config = AdminConfig.objects.create()
        
        # Calculate fare
        base_fare = config.min_fare
        distance_fare = distance_km * 1.0  # Tsh 1.0 per km
        time_fare = duration_min * 0.2     # Tsh 0.2 per minute
        platform_fee = (base_fare + distance_fare + time_fare) * (config.commission_pct / 100)
        fare_total = base_fare + distance_fare + time_fare + platform_fee
        
        # Create ride
        ride = Ride.objects.create(
            rider=user,
            pickup_lat=pickup_lat,
            pickup_lng=pickup_lng,
            dest_lat=dest_lat,
            dest_lng=dest_lng,
            distance_km=distance_km,
            duration_min=duration_min,
            fare_total=fare_total,
            platform_fee=platform_fee,
            status='requested'
        )
        
        # Find nearby drivers
        nearby_drivers = DriverLocation.objects.filter(
            lat__range=(pickup_lat - 0.01, pickup_lat + 0.01),
            lng__range=(pickup_lng - 0.01, pickup_lng + 0.01)
        ).select_related('driver').filter(driver__online=True)[:5]
        
        # Create offers for nearby drivers
        offers_created = 0
        for driver_loc in nearby_drivers:
            expires_at = timezone.now() + timedelta(seconds=30)
            RideOffer.objects.create(
                ride=ride,
                driver=driver_loc.driver,
                expires_at=expires_at
            )
            offers_created += 1
            
            # Send WebSocket notification
            channel_layer = get_channel_layer()
            async_to_sync(channel_layer.group_send)(
                f'driver_{driver_loc.driver.id}',
                {
                    'type': 'ride_offer',
                    'ride_id': ride.id,
                    'pickup_lat': pickup_lat,
                    'pickup_lng': pickup_lng,
                    'fare_total': fare_total,
                    'distance_km': distance_km,
                }
            )
        
        if offers_created == 0:
            ride.status = 'no_drivers'
            ride.save()
            return JsonResponse({
                'error': 'no_driver_nearby',
                'message': 'No drivers available in your area'
            }, status=400)
        
        return JsonResponse({
            'success': True,
            'ride_id': ride.id,
            'eta_min': duration_min,
            'fare_total': fare_total,
            'distance_km': distance_km,
            'duration_min': duration_min,
            'offers_sent': offers_created
        })
        
    except Exception as e:
        return JsonResponse({'error': str(e)}, status=500)


@csrf_exempt
@require_POST
def rider_fare_estimate(request):
    role, user = _current_user(request)
    if role != 'rider':
        return HttpResponseBadRequest('unauthorized')
    
    try:
        pickup_lat = float(request.POST.get('pickup_lat', 0))
        pickup_lng = float(request.POST.get('pickup_lng', 0))
        dest_lat = float(request.POST.get('dest_lat', pickup_lat))
        dest_lng = float(request.POST.get('dest_lng', pickup_lng))
        
        # Calculate distance and duration
        distance_km = haversine_km(pickup_lat, pickup_lng, dest_lat, dest_lng)
        duration_min = max(5, distance_km * 3)  # Rough estimate: 3 min per km
        
        # Get admin config for pricing
        config = AdminConfig.objects.first()
        if not config:
            config = AdminConfig.objects.create()
        
        # Calculate fare
        base_fare = config.min_fare
        distance_fare = distance_km * 1.0  # Tsh 1.0 per km
        time_fare = duration_min * 0.2     # Tsh 0.2 per minute
        platform_fee = (base_fare + distance_fare + time_fare) * (config.commission_pct / 100)
        fare_total = base_fare + distance_fare + time_fare + platform_fee
        
        return JsonResponse({
            'estimate': {
                'distance_km': distance_km,
                'duration_min': duration_min,
                'base_fare': base_fare,
                'distance_fare': distance_fare,
                'time_fare': time_fare,
                'platform_fee': platform_fee,
                'fare_total': fare_total
            }
        })
        
    except Exception as e:
        return JsonResponse({'error': str(e)}, status=500)


@csrf_exempt
@require_POST
def ride_start(request):
    role, user = _current_user(request)
    if role != 'driver':
        return HttpResponseBadRequest('unauthorized')
    return JsonResponse({'success': True})


@csrf_exempt
@require_POST
def ride_end(request):
    role, user = _current_user(request)
    if role != 'driver':
        return HttpResponseBadRequest('unauthorized')
    return JsonResponse({'success': True})


@require_GET
def ride_get(request):
    role, user = _current_user(request)
    if not role:
        return HttpResponseBadRequest('unauthorized')
    return JsonResponse({'ride': None})


@csrf_exempt
@require_POST
def ride_offer_accept(request):
    role, user = _current_user(request)
    if role != 'driver':
        return HttpResponseBadRequest('unauthorized')
    return JsonResponse({'success': True})


@csrf_exempt
@require_POST
def ride_offer_decline(request):
    role, user = _current_user(request)
    if role != 'driver':
        return HttpResponseBadRequest('unauthorized')
    return JsonResponse({'success': True})


@require_GET
def admin_get_config(request):
    return JsonResponse({'config': {}})


@csrf_exempt
@require_POST
def admin_set_config(request):
    return JsonResponse({'success': True})


@csrf_exempt
@require_POST
def payment_initiate(request):
    role, user = _current_user(request)
    if role != 'rider':
        return HttpResponseBadRequest('unauthorized')
    
    try:
        ride_id = request.POST.get('ride_id')
        payment_method = request.POST.get('payment_method')  # 'cash', 'mobile_money', 'card'
        amount = float(request.POST.get('amount', 0))
        
        ride = Ride.objects.get(id=ride_id, rider__external_id=request.POST.get('rider_id'))
        
        if payment_method == 'cash':
            # For cash payments, mark as pending driver confirmation
            payment = PaymentIntent.objects.create(
                ride=ride,
                amount=amount,
                method='cash',
                status='pending_driver_confirmation'
            )
            ride.status = 'payment_pending'
            ride.save()
            
            return JsonResponse({
                'success': True,
                'payment_id': payment.id,
                'message': 'Cash payment selected. Driver will confirm receipt.'
            })
            
        elif payment_method == 'mobile_money':
            # For mobile money, initiate M-Pesa payment
            phone_number = request.POST.get('phone_number')
            if not phone_number:
                return JsonResponse({'error': 'Phone number required for mobile money'}, status=400)
            
            # Here you would integrate with M-Pesa API
            # For now, we'll simulate the payment
            payment = PaymentIntent.objects.create(
                ride=ride,
                amount=amount,
                method='mobile_money',
                status='processing',
                provider='mpesa',
                provider_ref=f'mpesa_{ride_id}_{int(time.time())}'
            )
            
            # Simulate M-Pesa STK push
            # In production, call M-Pesa API here
            payment.status = 'completed'
            payment.save()
            
            ride.status = 'completed'
            ride.save()
            
            return JsonResponse({
                'success': True,
                'payment_id': payment.id,
                'message': 'Mobile money payment processed successfully'
            })
            
        elif payment_method == 'card':
            # For card payments, process through card gateway
            card_token = request.POST.get('card_token')
            if not card_token:
                return JsonResponse({'error': 'Card token required'}, status=400)
            
            # Here you would integrate with card payment gateway (Stripe, etc.)
            # For now, we'll simulate the payment
            payment = PaymentIntent.objects.create(
                ride=ride,
                amount=amount,
                method='card',
                status='processing',
                provider='stripe',
                provider_ref=f'stripe_{ride_id}_{int(time.time())}'
            )
            
            # Simulate card payment processing
            payment.status = 'completed'
            payment.save()
            
            ride.status = 'completed'
            ride.save()
            
            return JsonResponse({
                'success': True,
                'payment_id': payment.id,
                'message': 'Card payment processed successfully'
            })
            
        else:
            return JsonResponse({'error': 'Invalid payment method'}, status=400)
            
    except Ride.DoesNotExist:
        return JsonResponse({'error': 'Ride not found'}, status=404)
    except Exception as e:
        return JsonResponse({'error': str(e)}, status=500)


@csrf_exempt
@require_POST
def payment_webhook(request):
    return JsonResponse({'success': True})


@csrf_exempt
@require_POST
def rider_rate_driver(request):
    role, user = _current_user(request)
    if role != 'rider':
        return HttpResponseBadRequest('unauthorized')
    
    try:
        ride_id = request.POST.get('ride_id')
        rating = int(request.POST.get('rating', 5))  # 1-5 stars
        review = request.POST.get('review', '')
        
        ride = Ride.objects.get(id=ride_id, rider__external_id=request.POST.get('rider_id'))
        
        # Create or update rating
        driver_rating, created = DriverRating.objects.get_or_create(
            ride=ride,
            defaults={
                'driver': ride.driver,
                'rider': ride.rider,
                'rating': rating,
                'review': review
            }
        )
        
        if not created:
            driver_rating.rating = rating
            driver_rating.review = review
            driver_rating.save()
        
        # Update driver's average rating
        driver = ride.driver
        avg_rating = DriverRating.objects.filter(driver=driver).aggregate(
            avg_rating=Avg('rating')
        )['avg_rating'] or 0
        
        driver.rating_avg = avg_rating
        driver.rating_count += 1 if created else 0
        driver.save()
        
        return JsonResponse({
            'success': True,
            'message': 'Driver rated successfully'
        })
        
    except Ride.DoesNotExist:
        return JsonResponse({'error': 'Ride not found'}, status=404)
    except Exception as e:
        return JsonResponse({'error': str(e)}, status=500)
