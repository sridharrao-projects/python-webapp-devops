from decimal import Decimal

from django.test import TestCase
from django.urls import reverse
from django.utils import timezone

from accounts.models import BankAccountType, User, UserBankAccount
from transactions.constants import INTEREST
from transactions.tasks import calculate_interest


class TransactionTests(TestCase):

    def setUp(self):
        self.user = User.objects.create_user(email='ravi@example.com', password='pass12345')
        self.account = UserBankAccount.objects.create(
            user=self.user,
            account_type=BankAccountType.objects.get(name='Savings'),
            account_no=1000000001,
            gender='M',
        )
        self.client.force_login(self.user)

    def test_deposit_updates_balance(self):
        response = self.client.post(
            reverse('transactions:deposit_money'), {'amount': '500', 'transaction_type': 1}
        )
        self.assertRedirects(response, reverse('transactions:transaction_report'))
        self.account.refresh_from_db()
        self.assertEqual(self.account.balance, Decimal('500'))
        self.assertIsNotNone(self.account.interest_start_date)

    def test_deposit_below_minimum_is_rejected(self):
        response = self.client.post(
            reverse('transactions:deposit_money'), {'amount': '5', 'transaction_type': 1}
        )
        self.assertEqual(response.status_code, 200)
        self.account.refresh_from_db()
        self.assertEqual(self.account.balance, Decimal('0'))

    def test_cannot_withdraw_more_than_balance(self):
        self.account.balance = Decimal('100')
        self.account.save()
        response = self.client.post(
            reverse('transactions:withdraw_money'), {'amount': '150', 'transaction_type': 2}
        )
        self.assertEqual(response.status_code, 200)
        self.account.refresh_from_db()
        self.assertEqual(self.account.balance, Decimal('100'))

    def test_report_page(self):
        response = self.client.get(reverse('transactions:transaction_report'))
        self.assertEqual(response.status_code, 200)

    def test_interest_task(self):
        today = timezone.now().date()
        self.account.balance = Decimal('1000')
        self.account.initial_deposit_date = today
        self.account.interest_start_date = today
        self.account.save()

        calculate_interest()

        self.account.refresh_from_db()
        self.assertEqual(self.account.balance, Decimal('1010.00'))
        self.assertTrue(self.account.transactions.filter(transaction_type=INTEREST).exists())
