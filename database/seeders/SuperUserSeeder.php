<?php

namespace Database\Seeders;

use App\Models\User;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;
use Spatie\Permission\Models\Role;

class SuperUserSeeder extends Seeder
{
    /**
     * Run the database seeds.
     *
     * @return void
     */
    public function run()
    {
        $superAdmin = Role::create([
            'name' => 'Super Admin'
        ]);

        // Passwords come from .env (never commit them). If unset, a random one is generated and printed once.
        $user = User::create([
            'name' => 'Administrator',
            'email' => 'tariq@movrs.com',
            'password' => Hash::make($this->password('SUPER_ADMIN_PASSWORD', 'tariq@movrs.com')),
            'is_active' => 1,
            'is_super_admin' => true,
            'company_id' => null,
        ]);
        $user->assignRole($superAdmin);

        $user = User::create([
            'name' => 'hammadkhan',
            'email' => 'hk8986788@gmail.com',
            'password' => Hash::make($this->password('COMPANY_ADMIN_PASSWORD', 'hk8986788@gmail.com')),
            'is_active' => 1,
            'is_super_admin' => false,
            'company_id' => 1,
        ]);
        $user->assignRole('Admin'); // company admin of Moiz Traders (role created by PermissionsTableSeeder)
    }

    private function password(string $envKey, string $email): string
    {
        $password = env($envKey);

        if (!$password) {
            $password = Str::random(12);
            $this->command?->warn("{$envKey} not set in .env - generated password for {$email}: {$password}");
        }

        return $password;
    }
}
