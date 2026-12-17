<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        // 1) Tables created under WAMP's default MyISAM engine ignore transactions and
        //    foreign keys. Convert them all to InnoDB (no-op for tables already InnoDB).
        if (DB::getDriverName() === 'mysql') {
            $tables = DB::select(
                "SELECT table_name AS name FROM information_schema.tables
                 WHERE table_schema = DATABASE() AND table_type = 'BASE TABLE' AND engine <> 'InnoDB'"
            );
            foreach ($tables as $table) {
                DB::statement("ALTER TABLE `{$table->name}` ENGINE=InnoDB");
            }
        }

        // 2) Product and category codes only need to be unique within a company.
        Schema::table('products', function (Blueprint $table) {
            $table->dropUnique('products_product_code_unique');
            $table->unique(['company_id', 'product_code']);
        });

        Schema::table('categories', function (Blueprint $table) {
            $table->dropUnique('categories_category_code_unique');
            $table->unique(['company_id', 'category_code']);
        });
    }

    public function down(): void
    {
        Schema::table('products', function (Blueprint $table) {
            $table->dropUnique(['company_id', 'product_code']);
            $table->unique('product_code');
        });

        Schema::table('categories', function (Blueprint $table) {
            $table->dropUnique(['company_id', 'category_code']);
            $table->unique('category_code');
        });
    }
};
