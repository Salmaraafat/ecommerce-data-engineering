
from cryptography.hazmat.primitives.asymmetric import rsa
from cryptography.hazmat.primitives import serialization
from pathlib import Path

# Create secrets folder
folder = Path("secrets")
folder.mkdir(exist_ok=True)

# Generate RSA private key
private_key = rsa.generate_private_key(
    public_exponent=65537,
    key_size=2048
)

# Save private key
private_path = folder / "snowflake_rsa_key.p8"

private_bytes = private_key.private_bytes(
    encoding=serialization.Encoding.PEM,
    format=serialization.PrivateFormat.PKCS8,
    encryption_algorithm=serialization.NoEncryption()
)

private_path.write_bytes(private_bytes)

# Generate public key
public_key = private_key.public_key()

public_bytes = public_key.public_bytes(
    encoding=serialization.Encoding.PEM,
    format=serialization.PublicFormat.SubjectPublicKeyInfo
)

public_path = folder / "snowflake_rsa_key.pub"
public_path.write_bytes(public_bytes)

# Print public key only
public_text = public_bytes.decode()
public_body = "".join(public_text.splitlines()[1:-1])

print("RSA keys generated successfully!")
print("Private key:", private_path)
print("Public key:", public_path)
print("\nPUBLIC KEY:")
print(public_body)
