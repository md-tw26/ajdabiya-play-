from django.contrib.auth.hashers import Argon2PasswordHasher


class Argon2(Argon2PasswordHasher):
    """Argon2 with the settings OWASP gives for a small server.

    Django's own take 100 MB of memory for every sign-in, and three people at
    once would fill the memory of a free host.
    """

    time_cost = 2
    memory_cost = 19 * 1024
    parallelism = 1
