<?php

namespace Database\Seeders;

use App\Models\Company;
use Illuminate\Database\Seeder;
use Modules\People\Entities\Customer;

class WalkInCustomerSeeder extends Seeder
{
    /**
     * Give every company a default "Walk-in Customer" for counter/POS sales.
     */
    public function run()
    {
        Company::pluck('id')->each(fn ($companyId) => self::createFor($companyId));
    }

    public static function createFor(int $companyId): Customer
    {
        return Customer::withoutGlobalScopes()->firstOrCreate(
            ['company_id' => $companyId, 'customer_name' => 'Walk-in Customer'],
            [
                'customer_email' => 'walkin@customer.local',
                'customer_phone' => 'N/A',
                'city' => 'N/A',
                'country' => 'N/A',
                'address' => 'N/A',
            ]
        );
    }
}
