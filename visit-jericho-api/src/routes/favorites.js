const express = require('express');

const {
  loadProfileForUser,
  supabaseAdmin,
} = require('../middleware/adminAuth');

const router = express.Router();

/*
 * يتحقق أن المستخدم مسجل دخول.
 * يعمل مع visitor وstudent وfamily وvendor وغيرهم.
 */
async function requireUser(req, res, next) {
  const auth = req.headers.authorization;

  if (!auth) {
    return res.status(401).json({
      error: 'missing authorization header',
    });
  }

  if (!supabaseAdmin) {
    return res.status(503).json({
      error: 'auth service unavailable',
    });
  }

  try {
    const profile = await loadProfileForUser(auth);

    if (!profile) {
      return res.status(401).json({
        error: 'unauthorized',
      });
    }

    req.profile = profile;
    req.supabaseAdmin = supabaseAdmin;

    return next();
  } catch (err) {
    return res.status(500).json({
      error: String(err),
    });
  }
}

/*
 * GET /favorites/products
 *
 * يرجع IDs المنتجات المفضلة للمستخدم الحالي فقط.
 */
/*
 * GET /favorites/products
 *
 * يرجع جميع المنتجات المفضلة للمستخدم الحالي
 * مع بيانات المنتج والمحل.
 */
router.get('/products', requireUser, async (req, res) => {
  try {
    /*
     * 1. نجلب صفوف المفضلة الخاصة بالمستخدم الحالي فقط.
     */
    const {
      data: favoriteRows,
      error: favoritesError,
    } = await req.supabaseAdmin
      .from('favorite_products')
      .select('product_id, created_at')
      .eq('profile_id', req.profile.id)
      .order('created_at', {
        ascending: false,
      });

    if (favoritesError) {
      return res.status(400).json({
        error: favoritesError.message,
      });
    }

    const favorites = favoriteRows || [];

    const productIds = favorites
      .map((favorite) => favorite.product_id)
      .filter(Boolean);

    /*
     * إذا المستخدم لا يملك منتجات مفضلة.
     */
    if (productIds.length === 0) {
      return res.status(200).json({
        products: [],
        favoriteProductIds: [],
      });
    }

    /*
     * 2. نجلب بيانات المنتجات المفضلة.
     */
    const {
      data: productRows,
      error: productsError,
    } = await req.supabaseAdmin
      .from('vendor_products')
      .select('*')
      .in('id', productIds);

    if (productsError) {
      return res.status(400).json({
        error: productsError.message,
      });
    }

    const productsById = new Map(
      (productRows || []).map((product) => [
        product.id,
        product,
      ])
    );

    /*
     * 3. نجمع IDs المحلات المرتبطة بالمنتجات.
     */
    const shopIds = [
      ...new Set(
        (productRows || [])
          .map((product) => product.shop_id)
          .filter(Boolean)
      ),
    ];

    let shopRows = [];

    /*
     * 4. نجلب بيانات المحلات.
     */
    if (shopIds.length > 0) {
      const {
        data,
        error: shopsError,
      } = await req.supabaseAdmin
        .from('vendor_shops')
        .select('*')
        .in('id', shopIds);

      if (shopsError) {
        return res.status(400).json({
          error: shopsError.message,
        });
      }

      shopRows = data || [];
    }

    const shopsById = new Map(
      shopRows.map((shop) => [
        shop.id,
        shop,
      ])
    );

    /*
     * 5. نرتب المنتجات بنفس ترتيب إضافتها للمفضلة.
     */
    const products = favorites
      .map((favorite) => {
        const product = productsById.get(
          favorite.product_id
        );

        if (!product) {
          return null;
        }

        const shop = shopsById.get(
          product.shop_id
        );

        return {
          id: product.id,

          nameEn:
            product.name_en ??
            product.nameEn ??
            '',

          nameAr:
            product.name_ar ??
            product.nameAr ??
            '',

          descriptionEn:
            product.description_en ??
            product.descriptionEn ??
            '',

          descriptionAr:
            product.description_ar ??
            product.descriptionAr ??
            '',

          price: product.price ?? 0,

          currency:
            product.currency ?? 'ILS',

          imageUrl:
            product.image_url ??
            product.imageUrl ??
            '',

          isAvailable:
            product.is_available ??
            product.isAvailable ??
            true,

          shopId: product.shop_id ?? '',

          shop: shop
            ? {
                id: shop.id,

                nameEn:
                  shop.name_en ??
                  shop.nameEn ??
                  '',

                nameAr:
                  shop.name_ar ??
                  shop.nameAr ??
                  '',

                shopType:
                  shop.shop_type ??
                  shop.shopType ??
                  'other',

                coverImageUrl:
                  shop.cover_image_url ??
                  shop.coverImageUrl ??
                  '',
              }
            : null,

          favoritedAt: favorite.created_at,
        };
      })
      .filter((product) => product !== null);

    return res.status(200).json({
      products,

      favoriteProductIds: products.map(
        (product) => product.id
      ),
    });
  } catch (err) {
    return res.status(500).json({
      error: String(err),
    });
  }
});

/*
 * GET /favorites/products/:productId
 *
 * يفحص هل المنتج موجود في مفضلة المستخدم الحالي.
 */
router.get(
  '/products/:productId',
  requireUser,
  async (req, res) => {
    try {
      const productId = req.params.productId;

      const { data, error } = await req.supabaseAdmin
        .from('favorite_products')
        .select('id')
        .eq('profile_id', req.profile.id)
        .eq('product_id', productId)
        .maybeSingle();

      if (error) {
        return res.status(400).json({
          error: error.message,
        });
      }

      return res.status(200).json({
        productId,
        isFavorite: data != null,
      });
    } catch (err) {
      return res.status(500).json({
        error: String(err),
      });
    }
  }
);

/*
 * POST /favorites/products/:productId
 *
 * يضيف المنتج إلى مفضلة المستخدم الحالي.
 */
router.post(
  '/products/:productId',
  requireUser,
  async (req, res) => {
    try {
      const productId = req.params.productId;

      if (!productId) {
        return res.status(400).json({
          error: 'product id is required',
        });
      }

      // نتأكد أولًا أن المنتج موجود.
      const {
        data: product,
        error: productError,
      } = await req.supabaseAdmin
        .from('vendor_products')
        .select('id')
        .eq('id', productId)
        .maybeSingle();

      if (productError) {
        return res.status(400).json({
          error: productError.message,
        });
      }

      if (!product) {
        return res.status(404).json({
          error: 'product not found',
        });
      }

      /*
       * upsert يمنع تكرار نفس المنتج في مفضلة
       * نفس المستخدم، اعتمادًا على unique constraint.
       */
      const { data, error } = await req.supabaseAdmin
        .from('favorite_products')
        .upsert(
          {
            profile_id: req.profile.id,
            product_id: productId,
          },
          {
            onConflict: 'profile_id,product_id',
          }
        )
        .select(
          'id, profile_id, product_id, created_at'
        )
        .single();

      if (error) {
        return res.status(400).json({
          error: error.message,
        });
      }

      return res.status(201).json({
        ok: true,
        isFavorite: true,
        favorite: {
          id: data.id,
          profileId: data.profile_id,
          productId: data.product_id,
          createdAt: data.created_at,
        },
      });
    } catch (err) {
      return res.status(500).json({
        error: String(err),
      });
    }
  }
);

/*
 * DELETE /favorites/products/:productId
 *
 * يحذف المنتج من مفضلة المستخدم الحالي فقط.
 */
router.delete(
  '/products/:productId',
  requireUser,
  async (req, res) => {
    try {
      const productId = req.params.productId;

      const { error } = await req.supabaseAdmin
        .from('favorite_products')
        .delete()
        .eq('profile_id', req.profile.id)
        .eq('product_id', productId);

      if (error) {
        return res.status(400).json({
          error: error.message,
        });
      }

      return res.status(200).json({
        ok: true,
        productId,
        isFavorite: false,
      });
    } catch (err) {
      return res.status(500).json({
        error: String(err),
      });
    }
  }
);
// ==========================================================
// Favorite landmarks
// ==========================================================

// Get all favorite landmarks for the current user.
router.get('/landmarks', requireUser, async (req, res) => {
  try {
    const profileId = req.profile.id;
    const db = req.supabaseAdmin;

    const { data: favoriteRows, error: favoritesError } = await db
      .from('favorite_landmarks')
      .select('landmark_id, created_at')
      .eq('profile_id', profileId)
      .order('created_at', { ascending: false });

    if (favoritesError) {
      return res.status(400).json({
        error: favoritesError.message,
      });
    }

    if (!favoriteRows || favoriteRows.length === 0) {
      return res.status(200).json({
        landmarks: [],
        favoriteLandmarkIds: [],
      });
    }

    const landmarkIds = favoriteRows.map(
      (row) => row.landmark_id
    );

    const { data: landmarks, error: landmarksError } = await db
      .from('landmarks')
      .select(`
        id,
        slug,
        title_en,
        title_ar,
        description_en,
        description_ar,
        latitude,
        longitude,
        image_url,
        category,
        budget_tier,
        entry_cost_min,
        entry_cost_max,
        typical_duration_minutes,
        label_en,
        label_ar,
        is_active
      `)
      .in('id', landmarkIds)
      .eq('is_active', true);

    if (landmarksError) {
      return res.status(400).json({
        error: landmarksError.message,
      });
    }

    const landmarkById = new Map(
      (landmarks || []).map((landmark) => [
        landmark.id,
        landmark,
      ])
    );

    const favoriteDateById = new Map(
      favoriteRows.map((row) => [
        row.landmark_id,
        row.created_at,
      ])
    );

    // Preserve the favorites order.
    const orderedLandmarks = landmarkIds
      .map((landmarkId) => landmarkById.get(landmarkId))
      .filter(Boolean)
      .map((landmark) => ({
        id: landmark.id,
        slug: landmark.slug,

        title: landmark.title_en || '',
        titleAr: landmark.title_ar || '',

        subtitle: landmark.description_en || '',
        subtitleAr: landmark.description_ar || '',

        label: landmark.label_en || landmark.category || '',
        labelAr: landmark.label_ar || landmark.category || '',

        lat: Number(landmark.latitude),
        lng: Number(landmark.longitude),

        imageUrl: landmark.image_url || null,
        category: landmark.category || '',
        budgetTier: landmark.budget_tier || '',

        entryCostMin: landmark.entry_cost_min,
        entryCostMax: landmark.entry_cost_max,

        typicalDurationMinutes:
          landmark.typical_duration_minutes || 30,

        accent: '#4FD1C5',

        favoritedAt:
          favoriteDateById.get(landmark.id) || null,
      }));

    return res.status(200).json({
      landmarks: orderedLandmarks,
      favoriteLandmarkIds: landmarkIds,
    });
  } catch (error) {
    console.error('Get favorite landmarks error:', error);

    return res.status(500).json({
      error: 'Could not load favorite landmarks.',
    });
  }
});

// Check whether one landmark is favorited.
router.get(
  '/landmarks/:landmarkId',
  requireUser,
  async (req, res) => {
    try {
      const profileId = req.profile.id;
      const landmarkId = req.params.landmarkId;
      const db = req.supabaseAdmin;

      const { data, error } = await db
        .from('favorite_landmarks')
        .select('id')
        .eq('profile_id', profileId)
        .eq('landmark_id', landmarkId)
        .maybeSingle();

      if (error) {
        return res.status(400).json({
          error: error.message,
        });
      }

      return res.status(200).json({
        isFavorite: Boolean(data),
      });
    } catch (error) {
      console.error('Check favorite landmark error:', error);

      return res.status(500).json({
        error: 'Could not check favorite landmark.',
      });
    }
  }
);

// Add a landmark to favorites.
router.post(
  '/landmarks/:landmarkId',
  requireUser,
  async (req, res) => {
    try {
      const profileId = req.profile.id;
      const landmarkId = req.params.landmarkId;
      const db = req.supabaseAdmin;

      // Make sure the landmark exists.
      const { data: landmark, error: landmarkError } =
        await db
          .from('landmarks')
          .select('id, is_active')
          .eq('id', landmarkId)
          .maybeSingle();

      if (landmarkError) {
        return res.status(400).json({
          error: landmarkError.message,
        });
      }

      if (!landmark) {
        return res.status(404).json({
          error: 'Landmark not found.',
        });
      }

      if (landmark.is_active === false) {
        return res.status(400).json({
          error: 'This landmark is not active.',
        });
      }

      const { data, error } = await db
        .from('favorite_landmarks')
        .upsert(
          {
            profile_id: profileId,
            landmark_id: landmarkId,
          },
          {
            onConflict: 'profile_id,landmark_id',
          }
        )
        .select('id, profile_id, landmark_id, created_at')
        .single();

      if (error) {
        return res.status(400).json({
          error: error.message,
        });
      }

      return res.status(201).json({
        message: 'Landmark added to favorites.',
        favorite: data,
      });
    } catch (error) {
      console.error('Add favorite landmark error:', error);

      return res.status(500).json({
        error: 'Could not add landmark to favorites.',
      });
    }
  }
);

// Remove a landmark from favorites.
router.delete(
  '/landmarks/:landmarkId',
  requireUser,
  async (req, res) => {
    try {
      const profileId = req.profile.id;
      const landmarkId = req.params.landmarkId;
      const db = req.supabaseAdmin;

      const { error } = await db
        .from('favorite_landmarks')
        .delete()
        .eq('profile_id', profileId)
        .eq('landmark_id', landmarkId);

      if (error) {
        return res.status(400).json({
          error: error.message,
        });
      }

      return res.status(200).json({
        message: 'Landmark removed from favorites.',
      });
    } catch (error) {
      console.error('Remove favorite landmark error:', error);

      return res.status(500).json({
        error: 'Could not remove landmark from favorites.',
      });
    }
  }
);
module.exports = router;