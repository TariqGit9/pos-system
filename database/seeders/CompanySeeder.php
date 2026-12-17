<?php

namespace Database\Seeders;

use App\Models\Company;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Storage;
use Modules\Currency\Entities\Currency;

class CompanySeeder extends Seeder
{
    /**
     * Fill in company #1 (created by the company-scoping migration) with Moiz Traders' details and logo.
     */
    public function run()
    {
        $logoPath = 'companies/moiz-traders-logo.jpg';
        Storage::disk('public')->put($logoPath, file_get_contents(__DIR__ . '/assets/moiz-traders-logo.jpg'));

        $currency = Currency::where('code', 'PKR')->first() ?? Currency::first();

        Company::updateOrCreate(['id' => 1], [
            'name' => 'Moiz Traders',
            'email' => 'hk8986788@gmail.com',
            'phone' => '03175103064',
            'site_logo' => $logoPath,
            'default_currency_id' => $currency?->id,
            'default_currency_position' => 'prefix',
            'use_decimal' => true,
            'is_active' => true,
        ]);
    }
}
