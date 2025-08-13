from flask import Flask, request, jsonify
import jwt
import os
from datetime import datetime, timedelta

app = Flask(__name__)

# Secret key for encoding/decoding JWTs. Keep this safe!
JWT_SECRET_KEY = os.getenv("JWT_SECRET_KEY")
# A separate, static secret to protect the initial token creation endpoint.
AUTHSERVER_SECRET = os.getenv('AUTHSERVER_SECRET')

# Directory to store valid refresh tokens
DATA_DIR = './data'

# Check if essential secrets are set
if not JWT_SECRET_KEY or not AUTHSERVER_SECRET:
    raise RuntimeError("Required environment variables JWT_SECRET_KEY or AUTHSERVER_SECRET are not set.")

# Create the data directory if it doesn't exist
os.makedirs(DATA_DIR, exist_ok=True)


# --- Helper Function for Authorization Header ---

def is_authserver_request(request):
    """Checks for 'Authorization: Token AUTHSERVER_SECRET' header."""
    auth_header = request.headers.get('Authorization')
    if not auth_header:
        return False
    
    try:
        auth_type, provided_secret = auth_header.split()
        if auth_type.lower() == 'token' and provided_secret == AUTHSERVER_SECRET:
            return True
    except ValueError:
        return False
    return False

# --- API Endpoints ---

@app.route('/login', methods=['POST'])
def login():
    """
    Creates an initial Access and Refresh token pair.
    This endpoint is protected and should only be called by a trusted service.
    Requires header: 'Authorization: Token YOUR_AUTHSERVER_SECRET'
    Requires JSON payload: { "role": "some_role" }
    """
    # 1. Protect the endpoint
    if not is_authserver_request(request):
        return jsonify({"error": "Unauthorized: Invalid or missing server secret"}), 401

    # 2. Validate the incoming payload
    payload = request.json
    if not payload or not payload.get('role'):
        return jsonify({"error": "Role is required in payload"}), 400
    
    role = payload['role']

    # 3. Create the Access Token (short-lived)
    access_exp = datetime.utcnow() + timedelta(hours=42)
    access_payload = {'role': role, 'exp': access_exp, 'type': 'access'}
    access_token = jwt.encode(access_payload, JWT_SECRET_KEY, algorithm='HS256')

    # 4. Create the Refresh Token (long-lived)
    refresh_exp = datetime.utcnow() + timedelta(days=2000)
    refresh_payload = {'role': role, 'exp': refresh_exp, 'type': 'refresh'}
    refresh_token = jwt.encode(refresh_payload, JWT_SECRET_KEY, algorithm='HS256')

    # 5. Store the refresh token to mark it as valid
    # The filename is the token itself. This is a simple storage mechanism.
    try:
        with open(os.path.join(DATA_DIR, refresh_token), 'w') as f:
            f.write(str(datetime.utcnow())) # Store creation time or any other metadata
    except OSError as e:
        # Handle potential errors like filename too long if the token is very large
        return jsonify({"error": f"Could not store refresh token: {e}"}), 500


    return jsonify({
        "access_token": access_token,
        "refresh_token": refresh_token
    })


@app.route('/refresh', methods=['POST'])
def refresh_token():
    """
    Creates a new access token from a valid refresh token.
    This is the function that replaces your original '/create'.
    Requires header: 'Authorization: Bearer YOUR_REFRESH_TOKEN'
    """
    auth_header = request.headers.get('Authorization')
    if not auth_header or not auth_header.startswith('Bearer '):
        return jsonify({"error": "Authorization header with Bearer token is required"}), 401

    refresh_token = auth_header.split(' ')[1]
    
    # 1. Check if the refresh token is in our storage (i.e., it is valid and not revoked)
    refresh_token_path = os.path.join(DATA_DIR, refresh_token)
    if not os.path.exists(refresh_token_path):
        return jsonify({"error": "Invalid or revoked refresh token"}), 401
    
    # 2. Validate the JWT itself (signature, expiration)
    try:
        payload = jwt.decode(refresh_token, JWT_SECRET_KEY, algorithms=['HS256'])
        
        # Optional: Extra check to ensure it's a refresh token
        if payload.get('type') != 'refresh':
            return jsonify({"error": "Invalid token type"}), 401

    except jwt.ExpiredSignatureError:
        # Clean up expired token file from storage
        os.remove(refresh_token_path)
        return jsonify({"error": "Refresh token has expired"}), 401
    except jwt.InvalidTokenError:
        return jsonify({"error": "Invalid refresh token"}), 401

    # 3. Create a new access token using the claims from the refresh token
    new_access_exp = datetime.utcnow() + timedelta(hours=1)
    new_access_payload = {
        'role': payload['role'], 
        'exp': new_access_exp,
        'type': 'access'
    }
    new_access_token = jwt.encode(new_access_payload, JWT_SECRET_KEY, algorithm='HS256')
    
    return jsonify({"access_token": new_access_token})


@app.route('/logout', methods=['POST'])
def logout():
    """
    Revokes a refresh token by deleting it from storage.
    Requires header: 'Authorization: Bearer YOUR_REFRESH_TOKEN'
    """
    auth_header = request.headers.get('Authorization')
    if not auth_header or not auth_header.startswith('Bearer '):
        return jsonify({"error": "Authorization header with Bearer token is required"}), 401

    refresh_token = auth_header.split(' ')[1]
    refresh_token_path = os.path.join(DATA_DIR, refresh_token)

    # Invalidate the token by deleting its file
    if os.path.exists(refresh_token_path):
        os.remove(refresh_token_path)
        return jsonify({"message": "Successfully logged out"}), 200
    else:
        # The token was already invalid or revoked
        return jsonify({"error": "Invalid or already revoked refresh token"}), 401

@app.route('/verify', methods=['POST'])
def verify_token():
    token = request.json.get('token')
    try:
        decoded_token = jwt.decode(token, JWT_SECRET_KEY, algorithms=['HS256'])
        return jsonify({"status": "valid", "decoded": decoded_token})
    except jwt.ExpiredSignatureError:
        return jsonify({"status": "expired"})
    except jwt.InvalidTokenError:
        return jsonify({"status": "invalid"})

if __name__ == "__main__":
    app.run(host='0.0.0.0', port=5000, debug=True)
