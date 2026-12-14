<?php

namespace Database\Seeders;

use App\Models\Interest;
use Illuminate\Database\Seeder;

class InterestSeeder extends Seeder
{
    /**
     * Seed the fourteen interests offered by the application.
     */
    public function run(): void
    {
        $interests = [
            ['name' => 'Music', 'slug' => 'music', 'category' => 'Entertainment', 'icon' => 'music_note'],
            ['name' => 'Movies & Series', 'slug' => 'movies-and-series', 'category' => 'Entertainment', 'icon' => 'movie'],
            ['name' => 'Gaming', 'slug' => 'gaming', 'category' => 'Entertainment', 'icon' => 'sports_esports'],
            ['name' => 'Photography', 'slug' => 'photography', 'category' => 'Creative', 'icon' => 'photo_camera'],
            ['name' => 'Traveling', 'slug' => 'traveling', 'category' => 'Lifestyle', 'icon' => 'flight'],
            ['name' => 'Sports', 'slug' => 'sports', 'category' => 'Sports', 'icon' => 'sports_soccer'],
            ['name' => 'Reading', 'slug' => 'reading', 'category' => 'Lifestyle', 'icon' => 'menu_book'],
            ['name' => 'Cooking', 'slug' => 'cooking', 'category' => 'Lifestyle', 'icon' => 'restaurant'],
            ['name' => 'Art & Design', 'slug' => 'art-and-design', 'category' => 'Creative', 'icon' => 'palette'],
            ['name' => 'Fitness', 'slug' => 'fitness', 'category' => 'Sports', 'icon' => 'fitness_center'],
            ['name' => 'Technology', 'slug' => 'technology', 'category' => 'Technology', 'icon' => 'devices'],
            ['name' => 'Cafe Hopping', 'slug' => 'cafe-hopping', 'category' => 'Lifestyle', 'icon' => 'local_cafe'],
            ['name' => 'Dancing', 'slug' => 'dancing', 'category' => 'Creative', 'icon' => 'music_note'],
            ['name' => 'Singing', 'slug' => 'singing', 'category' => 'Creative', 'icon' => 'mic'],
        ];

        foreach ($interests as $sortOrder => $interest) {
            Interest::updateOrCreate(
                ['slug' => $interest['slug']],
                [
                    'name' => $interest['name'],
                    'icon' => $interest['icon'],
                    'category' => $interest['category'],
                    'sort_order' => $sortOrder,
                    'is_active' => true,
                ],
            );
        }
    }
}
