from django.conf import settings
from django.test import TestCase
from django.urls import reverse

from .models import BankAccountType, User


class RegistrationTests(TestCase):

    def test_seeded_account_types(self):
        names = set(BankAccountType.objects.values_list('name', flat=True))
        self.assertTrue({'Savings', 'Current'} <= names)

    def test_register_creates_bank_account(self):
        savings = BankAccountType.objects.get(name='Savings')
        response = self.client.post(reverse('accounts:user_registration'), {
            'first_name': 'Asha',
            'last_name': 'Rao',
            'email': 'asha@example.com',
            'password1': 'Str0ng-Passw0rd!',
            'password2': 'Str0ng-Passw0rd!',
            'account_type': savings.id,
            'gender': 'F',
            'birth_date': '1990-04-12',
            'street_address': '12 MG Road',
            'city': 'Hyderabad',
            'postal_code': '500001',
            'country': 'India',
        })
        self.assertRedirects(response, reverse('transactions:deposit_money'))

        user = User.objects.get(email='asha@example.com')
        self.assertEqual(
            user.account.account_no, user.id + settings.ACCOUNT_NUMBER_START_FROM
        )
        self.assertEqual(user.address.city, 'Hyderabad')


class HealthTests(TestCase):

    def test_health(self):
        response = self.client.get(reverse('health'))
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()['database'], 'up')
