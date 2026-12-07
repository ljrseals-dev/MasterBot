"""Independent check of tb_mem_crypto.v expected values (no HDL simulator needed).
128-bit case uses the `cryptography` library (standard AES-GCM).
64-bit case uses the RTL's convention: C = P ^ keystream[127:64], len(C)=DATA_W bits."""
from cryptography.hazmat.primitives.ciphers.aead import AESGCM
from cryptography.hazmat.primitives.ciphers import Cipher, algorithms, modes
import sys
def gmul(x, y):
    z, v = 0, y
    for i in range(128):
        if (x >> (127 - i)) & 1: z ^= v
        v = (v >> 1) ^ (0xE1 << 120) if v & 1 else v >> 1
    return z
def ecb(key, blk):
    e = Cipher(algorithms.AES(key), modes.ECB()).encryptor()
    return e.update(blk) + e.finalize()
def gcm_trunc(key, nonce, p, bits):
    H = int.from_bytes(ecb(key, bytes(16)), "big")
    ej0 = int.from_bytes(ecb(key, nonce + (1).to_bytes(4, "big")), "big")
    ks = int.from_bytes(ecb(key, nonce + (2).to_bytes(4, "big")), "big")
    c = p ^ (ks >> (128 - bits))
    ct = c << (128 - bits)
    g = gmul(ct, H); g = gmul(g ^ bits, H)
    return c, g ^ ej0
ok = True
def chk(name, got, exp):
    global ok
    good = got == exp; ok &= good
    print(("PASS " if good else "FAIL ") + name, "" if good else f"got {got:x} exp {exp:x}")
k, n = bytes(16), bytes(12)
for p, ec, et, tag in [
    (0, 0x0388dace60b6a392f328c2b971b2fe78, 0xab6e47d42cec13bdf53a67b21257bddf, "NIST TC2"),
    (0x0123456789ABCDEFFEDCBA9876543210, 0x02ab9fa9e91d6e7d0df4782107e6cc68, 0x79c4071f28ff9f132b2f01ecd8822662, "128b nonzero P")]:
    out = AESGCM(k).encrypt(n, p.to_bytes(16, "big"), None)
    chk(tag + " ciphertext", int.from_bytes(out[:16], "big"), ec)
    chk(tag + " tag", int.from_bytes(out[16:], "big"), et)
c, t = gcm_trunc(k, n, 0x0123456789ABCDEF, 64)
chk("64b ciphertext", c, 0x02ab9fa9e91d6e7d)
chk("64b tag", t, 0xdbd990c2c1ac45e54cc059fb4c6e9287)
print("ALL VECTORS MATCH" if ok else "MISMATCH"); sys.exit(0 if ok else 1)
