<?php

namespace App\Http\Controllers;

use App\Http\Resources\CampusResource;
use App\Http\Resources\InterestResource;
use App\Models\Campus;
use App\Models\Interest;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

class ReferenceDataController extends Controller
{
    /**
     * Return every active campus.
     */
    public function campuses(): AnonymousResourceCollection
    {
        return CampusResource::collection(
            Campus::query()
                ->where('is_active', true)
                ->orderBy('name')
                ->get(),
        );
    }

    /**
     * Return every active interest in display order.
     */
    public function interests(): AnonymousResourceCollection
    {
        return InterestResource::collection(
            Interest::query()
                ->where('is_active', true)
                ->orderBy('sort_order')
                ->orderBy('name')
                ->get(),
        );
    }
}
