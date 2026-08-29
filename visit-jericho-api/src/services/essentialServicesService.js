const SERVICE_LABELS = {
  hospital: { en: 'Hospital', ar: 'مستشفى', color: '#EF4444' },
  pharmacy: { en: 'Pharmacy', ar: 'صيدلية', color: '#22C55E' },
  supermarket: { en: 'Supermarket', ar: 'سوبرماركت', color: '#F59E0B' },
  mall: { en: 'Mall', ar: 'مول', color: '#A855F7' },
  atm: { en: 'ATM', ar: 'صراف', color: '#3B82F6' },
  restaurant: { en: 'Restaurant', ar: 'مطعم', color: '#F97316' },
  police: { en: 'Police', ar: 'شرطة', color: '#6366F1' },
  mosque: { en: 'Mosque', ar: 'مسجد', color: '#14B8A6' },
};

async function loadEssentialServices(supabaseAdmin, destinationSlug = 'jericho-palestine') {
  if (!supabaseAdmin) return [];

  const { data, error } = await supabaseAdmin
    .from('essential_services')
    .select('slug, title_en, title_ar, service_type, latitude, longitude, address_hint, priority, destination_slug')
    .eq('is_active', true)
    .eq('destination_slug', destinationSlug)
    .order('priority', { ascending: false });

  if (error) {
    console.warn('essential_services load warning:', error.message);
    return [];
  }

  return (data || []).map((row) => {
    const meta = SERVICE_LABELS[row.service_type] || {
      en: row.service_type,
      ar: row.service_type,
      color: '#94A3B8',
    };
    return {
      slug: row.slug,
      title: row.title_en,
      titleAr: row.title_ar || '',
      serviceType: row.service_type,
      typeLabel: meta.en,
      typeLabelAr: meta.ar,
      color: meta.color,
      lat: row.latitude,
      lng: row.longitude,
      addressHint: row.address_hint || '',
      priority: row.priority,
    };
  });
}

module.exports = { loadEssentialServices, SERVICE_LABELS };
