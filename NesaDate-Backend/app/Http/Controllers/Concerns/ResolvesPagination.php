<?php

namespace App\Http\Controllers\Concerns;

use Illuminate\Http\Request;

trait ResolvesPagination
{
    /**
     * Resolve the validated page size for a listing endpoint.
     */
    protected function perPage(Request $request): int
    {
        $validated = $request->validate([
            'per_page' => ['sometimes', 'integer', 'min:1', 'max:50'],
        ]);

        return (int) ($validated['per_page'] ?? 15);
    }
}
