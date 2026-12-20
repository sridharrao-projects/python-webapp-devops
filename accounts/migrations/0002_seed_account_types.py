from django.db import migrations

ACCOUNT_TYPES = [
    # name, max withdrawal, annual interest %, interest calculations per year
    ('Savings', 50000, 4.00, 4),
    ('Current', 200000, 0.00, 1),
]


def seed(apps, schema_editor):
    BankAccountType = apps.get_model('accounts', 'BankAccountType')
    for name, max_withdrawal, rate, per_year in ACCOUNT_TYPES:
        BankAccountType.objects.get_or_create(
            name=name,
            defaults={
                'maximum_withdrawal_amount': max_withdrawal,
                'annual_interest_rate': rate,
                'interest_calculation_per_year': per_year,
            },
        )


def unseed(apps, schema_editor):
    BankAccountType = apps.get_model('accounts', 'BankAccountType')
    BankAccountType.objects.filter(name__in=[a[0] for a in ACCOUNT_TYPES]).delete()


class Migration(migrations.Migration):

    dependencies = [
        ('accounts', '0001_initial'),
    ]

    operations = [
        migrations.RunPython(seed, unseed),
    ]
