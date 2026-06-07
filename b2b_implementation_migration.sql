-- =============================================
-- B2B Implementation Migration
-- Adds necessary columns and tables for B2B functionality
-- =============================================

-- First, add the user_type column to profiles table
ALTER TABLE profiles 
ADD COLUMN IF NOT EXISTS user_type TEXT DEFAULT 'personal' CHECK (user_type IN ('personal', 'business'));

-- Add business-related columns to profiles table
ALTER TABLE profiles 
ADD COLUMN IF NOT EXISTS business_name TEXT,
ADD COLUMN IF NOT EXISTS business_type TEXT,
ADD COLUMN IF NOT EXISTS year_established INTEGER,
ADD COLUMN IF NOT EXISTS business_email TEXT,
ADD COLUMN IF NOT EXISTS website TEXT,
ADD COLUMN IF NOT EXISTS business_description TEXT,
ADD COLUMN IF NOT EXISTS logo_url TEXT,
ADD COLUMN IF NOT EXISTS banner_url TEXT,
ADD COLUMN IF NOT EXISTS verification_status TEXT DEFAULT 'unverified' CHECK (verification_status IN ('unverified', 'pending', 'verified', 'rejected')),
ADD COLUMN IF NOT EXISTS verification_expires_at TIMESTAMPTZ,
ADD COLUMN IF NOT EXISTS verified_at TIMESTAMPTZ,
ADD COLUMN IF NOT EXISTS kyc_completed BOOLEAN DEFAULT FALSE,
ADD COLUMN IF NOT EXISTS kyc_completed_at TIMESTAMPTZ;

-- Create index for business profiles
CREATE INDEX IF NOT EXISTS idx_profiles_user_type_business ON profiles(user_type) WHERE user_type = 'business';
CREATE INDEX IF NOT EXISTS idx_profiles_verification_status ON profiles(verification_status);

-- Create business_categories table for B2B specific categories
CREATE TABLE IF NOT EXISTS business_categories (
    id SERIAL PRIMARY KEY,
    name TEXT NOT NULL UNIQUE,
    description TEXT,
    parent_id INTEGER REFERENCES business_categories(id),
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Insert B2B categories
INSERT INTO business_categories (name, description) VALUES
('Professional Services', 'Consulting, legal, accounting, and other professional services'),
('Technology Services', 'IT support, software development, web design, and tech consulting'),
('Marketing & Advertising', 'Digital marketing, branding, content creation, and advertising services'),
('Construction & Trades', 'Building, renovation, electrical, plumbing, and trade services'),
('Business Equipment', 'Office equipment, machinery, tools, and business hardware'),
('Logistics & Transportation', 'Shipping, delivery, warehousing, and transportation services'),
('Financial Services', 'Business loans, accounting, bookkeeping, and financial consulting'),
('Manufacturing & Production', 'Custom manufacturing, production services, and industrial equipment'),
('Training & Education', 'Corporate training, skill development, and educational services'),
('Health & Safety', 'Workplace safety, health services, and compliance consulting')
ON CONFLICT (name) DO NOTHING;

-- Create business_reviews table for B2B specific reviews
CREATE TABLE IF NOT EXISTS business_reviews (
    id SERIAL PRIMARY KEY,
    reviewer_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    business_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    listing_id INTEGER REFERENCES listings(id) ON DELETE SET NULL,
    rating INTEGER NOT NULL CHECK (rating >= 1 AND rating <= 5),
    review_text TEXT,
    service_quality_rating INTEGER CHECK (service_quality_rating >= 1 AND service_quality_rating <= 5),
    communication_rating INTEGER CHECK (communication_rating >= 1 AND communication_rating <= 5),
    timeliness_rating INTEGER CHECK (timeliness_rating >= 1 AND timeliness_rating <= 5),
    value_rating INTEGER CHECK (value_rating >= 1 AND value_rating <= 5),
    would_recommend BOOLEAN DEFAULT true,
    is_verified BOOLEAN DEFAULT false,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(reviewer_id, business_id, listing_id)
);

-- Create indexes for business_reviews
CREATE INDEX IF NOT EXISTS idx_business_reviews_business_id ON business_reviews(business_id);
CREATE INDEX IF NOT EXISTS idx_business_reviews_reviewer_id ON business_reviews(reviewer_id);
CREATE INDEX IF NOT EXISTS idx_business_reviews_listing_id ON business_reviews(listing_id);
CREATE INDEX IF NOT EXISTS idx_business_reviews_rating ON business_reviews(rating);

-- Create business_certifications table
CREATE TABLE IF NOT EXISTS business_certifications (
    id SERIAL PRIMARY KEY,
    business_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    certification_name TEXT NOT NULL,
    issuing_authority TEXT NOT NULL,
    certification_number TEXT,
    issue_date DATE,
    expiry_date DATE,
    document_url TEXT,
    is_verified BOOLEAN DEFAULT false,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Create index for business_certifications
CREATE INDEX IF NOT EXISTS idx_business_certifications_business_id ON business_certifications(business_id);

-- Add B2B specific columns to listings table
ALTER TABLE listings 
ADD COLUMN IF NOT EXISTS is_b2b_listing BOOLEAN DEFAULT false,
ADD COLUMN IF NOT EXISTS minimum_order_quantity INTEGER,
ADD COLUMN IF NOT EXISTS bulk_pricing JSONB,
ADD COLUMN IF NOT EXISTS service_duration TEXT,
ADD COLUMN IF NOT EXISTS delivery_timeframe TEXT,
ADD COLUMN IF NOT EXISTS payment_terms TEXT,
ADD COLUMN IF NOT EXISTS requires_consultation BOOLEAN DEFAULT false;

-- Create index for B2B listings
CREATE INDEX IF NOT EXISTS idx_listings_is_b2b ON listings(is_b2b_listing) WHERE is_b2b_listing = true;

-- Create business_inquiries table for B2B specific inquiries
CREATE TABLE IF NOT EXISTS business_inquiries (
    id SERIAL PRIMARY KEY,
    inquirer_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    business_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    listing_id INTEGER REFERENCES listings(id) ON DELETE SET NULL,
    inquiry_type TEXT NOT NULL CHECK (inquiry_type IN ('quote_request', 'service_inquiry', 'partnership', 'bulk_order', 'consultation')),
    subject TEXT NOT NULL,
    message TEXT NOT NULL,
    budget_range TEXT,
    timeline TEXT,
    status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'responded', 'in_progress', 'completed', 'cancelled')),
    response_message TEXT,
    responded_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Create indexes for business_inquiries
CREATE INDEX IF NOT EXISTS idx_business_inquiries_inquirer_id ON business_inquiries(inquirer_id);
CREATE INDEX IF NOT EXISTS idx_business_inquiries_business_id ON business_inquiries(business_id);
CREATE INDEX IF NOT EXISTS idx_business_inquiries_status ON business_inquiries(status);

-- Update RLS policies for new tables

-- Business reviews RLS
ALTER TABLE business_reviews ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view all business reviews" ON business_reviews
    FOR SELECT USING (true);

CREATE POLICY "Users can create reviews for businesses they've worked with" ON business_reviews
    FOR INSERT WITH CHECK (auth.uid() = reviewer_id);

CREATE POLICY "Users can update their own reviews" ON business_reviews
    FOR UPDATE USING (auth.uid() = reviewer_id);

CREATE POLICY "Users can delete their own reviews" ON business_reviews
    FOR DELETE USING (auth.uid() = reviewer_id);

-- Business certifications RLS
ALTER TABLE business_certifications ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view all business certifications" ON business_certifications
    FOR SELECT USING (true);

CREATE POLICY "Business owners can manage their certifications" ON business_certifications
    FOR ALL USING (auth.uid() = business_id);

-- Business inquiries RLS
ALTER TABLE business_inquiries ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view inquiries they're involved in" ON business_inquiries
    FOR SELECT USING (auth.uid() = inquirer_id OR auth.uid() = business_id);

CREATE POLICY "Users can create inquiries" ON business_inquiries
    FOR INSERT WITH CHECK (auth.uid() = inquirer_id);

CREATE POLICY "Business owners can update inquiries sent to them" ON business_inquiries
    FOR UPDATE USING (auth.uid() = business_id);

-- Create function to automatically verify businesses after 12 hours
CREATE OR REPLACE FUNCTION auto_verify_business()
RETURNS void AS $$
BEGIN
    UPDATE profiles 
    SET verification_status = 'verified',
        verified_at = NOW()
    WHERE user_type = 'business' 
    AND verification_status = 'unverified'
    AND verification_expires_at IS NOT NULL
    AND verification_expires_at <= NOW();
END;
$$ LANGUAGE plpgsql;

-- Create a trigger to run the auto-verification function
-- Note: In production, this should be run as a scheduled job/cron
-- For now, we'll create the function and it can be called manually or via a scheduler

-- Update the profiles trigger to handle business profile creation
CREATE OR REPLACE FUNCTION handle_new_user()
RETURNS trigger AS $$
BEGIN
  INSERT INTO public.profiles (id, display_name, created_at, updated_at)
  VALUES (
    new.id,
    COALESCE(new.raw_user_meta_data->>'display_name', split_part(new.email, '@', 1)),
    now(),
    now()
  );
  RETURN new;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Add business-specific validation constraints
ALTER TABLE profiles 
ADD CONSTRAINT IF NOT EXISTS check_business_fields 
CHECK (
    (user_type != 'business') OR 
    (user_type = 'business' AND business_name IS NOT NULL AND business_description IS NOT NULL)
);

-- Create view for business statistics
CREATE OR REPLACE VIEW business_stats AS
SELECT 
    p.id,
    p.business_name,
    p.verification_status,
    COUNT(DISTINCT l.id) as total_listings,
    COUNT(DISTINCT CASE WHEN l.status = 'available' THEN l.id END) as active_listings,
    COALESCE(AVG(br.rating), 0) as average_rating,
    COUNT(DISTINCT br.id) as total_reviews,
    COUNT(DISTINCT t.id) as total_trades,
    p.created_at as business_since
FROM profiles p
LEFT JOIN listings l ON p.id = l.user_id
LEFT JOIN business_reviews br ON p.id = br.business_id
LEFT JOIN trades t ON (p.id = t.proposer_id OR p.id = t.receiver_id)
WHERE p.user_type = 'business'
GROUP BY p.id, p.business_name, p.verification_status, p.created_at;

-- Grant necessary permissions
GRANT SELECT ON business_stats TO authenticated;
GRANT SELECT ON business_categories TO authenticated;

-- Create notification triggers for business events
CREATE OR REPLACE FUNCTION notify_business_verification()
RETURNS trigger AS $$
BEGIN
    IF OLD.verification_status != NEW.verification_status AND NEW.verification_status = 'verified' THEN
        INSERT INTO notifications (user_id, type, title, message, data)
        VALUES (
            NEW.id,
            'business_verified',
            'Business Verified!',
            'Congratulations! Your business profile has been verified. You now have access to all B2B features.',
            jsonb_build_object('business_name', NEW.business_name)
        );
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE TRIGGER business_verification_notification
    AFTER UPDATE ON profiles
    FOR EACH ROW
    WHEN (OLD.verification_status IS DISTINCT FROM NEW.verification_status)
    EXECUTE FUNCTION notify_business_verification();

-- Add indexes for better performance
CREATE INDEX IF NOT EXISTS idx_profiles_business_name ON profiles(business_name) WHERE user_type = 'business';
CREATE INDEX IF NOT EXISTS idx_listings_seller_type ON listings(seller_id) 
    WHERE seller_id IN (SELECT id FROM profiles WHERE user_type = 'business');

COMMENT ON TABLE business_reviews IS 'Reviews and ratings for business profiles';
COMMENT ON TABLE business_certifications IS 'Professional certifications for businesses';
COMMENT ON TABLE business_inquiries IS 'B2B inquiries and quote requests';
COMMENT ON VIEW business_stats IS 'Aggregated statistics for business profiles';