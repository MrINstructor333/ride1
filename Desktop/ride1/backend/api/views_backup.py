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
from .models import Driver, DriverLocation, Ride, AdminConfig, Rider, OtpCode, RideOffer, DeviceToken, PaymentIntent, AuditLog
from .utils import haversine_km, send_sms
from .serializers import DriverLocationOut, RideOut
from django.db import connection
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
            full_name=name,
            email=email
        )
        
        # Generate JWT token
        token = _jwt_issue({
            'role': 'rider',
            'sub': rider.external_id,
            'name': rider.full_name
        })
        
        return JsonResponse({
            'success': True,
            'token': token,
            'user': {
                'id': rider.external_id,
                'name': rider.full_name,
                'email': rider.email,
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
            full_name=name,
            email=email,
            license_number=license_number,
            vehicle_make=vehicle_make,
            vehicle_model=vehicle_model,
            vehicle_year=year,
            vehicle_color=vehicle_color,
            vehicle_plate=vehicle_plate,
            kyc_status='pending',
            background_check_status='pending',
            is_online=False
        )
        
        # Generate JWT token
        token = _jwt_issue({
            'role': 'driver',
            'sub': driver.external_id,
            'name': driver.full_name
        })
        
        return JsonResponse({
            'success': True,
            'token': token,
            'user': {
                'id': driver.external_id,
                'name': driver.full_name,
                'email': driver.email,
                'phone': driver.phone,
                'role': 'driver',
                'kyc_status': driver.kyc_status,
                'vehicle': {
                    'make': driver.vehicle_make,
                    'model': driver.vehicle_model,
                    'year': driver.vehicle_year,
                    'color': driver.vehicle_color,
                    'plate': driver.vehicle_plate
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
