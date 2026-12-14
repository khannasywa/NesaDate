<?php

namespace Database\Seeders;

use App\Models\Campus;
use Illuminate\Database\Seeder;

class CampusSeeder extends Seeder
{
    /**
     * Seed the eleven UNESA campuses used by the application.
     */
    public function run(): void
    {
        $campuses = [
            ['name' => 'Unesa Kampus 1, Ketintang', 'slug' => 'unesa-kampus-1-ketintang', 'city' => 'Surabaya', 'province' => 'Jawa Timur'],
            ['name' => 'Unesa Kampus 2, Lidah Wetan', 'slug' => 'unesa-kampus-2-lidah-wetan', 'city' => 'Surabaya', 'province' => 'Jawa Timur'],
            ['name' => 'Unesa Kampus 3, Magetan', 'slug' => 'unesa-kampus-3-magetan', 'city' => 'Magetan', 'province' => 'Jawa Timur'],
            ['name' => 'Unesa Kampus 4, Gedangan', 'slug' => 'unesa-kampus-4-gedangan', 'city' => 'Sidoarjo', 'province' => 'Jawa Timur'],
            ['name' => 'Unesa Kampus 5, Magetan', 'slug' => 'unesa-kampus-5-magetan', 'city' => 'Magetan', 'province' => 'Jawa Timur'],
            ['name' => 'Unesa Kampus 6, Pacet', 'slug' => 'unesa-kampus-6-pacet', 'city' => 'Mojokerto', 'province' => 'Jawa Timur'],
            ['name' => 'Unesa Kampus 7, IKN', 'slug' => 'unesa-kampus-7-ikn', 'city' => 'Penajam Paser Utara', 'province' => 'Kalimantan Timur'],
            ['name' => 'Unesa Kampus 8, Manyar', 'slug' => 'unesa-kampus-8-manyar', 'city' => 'Gresik', 'province' => 'Jawa Timur'],
            ['name' => 'Unesa Kampus 9, Kawung', 'slug' => 'unesa-kampus-9-kawung', 'city' => 'Surabaya', 'province' => 'Jawa Timur'],
            ['name' => 'Unesa Kampus 10, Teratai', 'slug' => 'unesa-kampus-10-teratai', 'city' => 'Surabaya', 'province' => 'Jawa Timur'],
            ['name' => 'Unesa Kampus 11, Prigen', 'slug' => 'unesa-kampus-11-prigen', 'city' => 'Pasuruan', 'province' => 'Jawa Timur'],
        ];

        foreach ($campuses as $campus) {
            Campus::updateOrCreate(
                ['slug' => $campus['slug']],
                [
                    'name' => $campus['name'],
                    'city' => $campus['city'],
                    'province' => $campus['province'],
                    'is_active' => true,
                ],
            );
        }
    }
}
