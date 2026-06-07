-- =============================================
-- Business Services Enhancement Migration
-- Adds fields and features to support business-to-business service exchanges
-- =============================================

-- Add business-specific fields to profiles table
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS business_name VARCHAR(255);
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS business_type VARCHAR(100); -- 'individual', 'small_business', 'enterprise'
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS business_description TEXT;
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS business_license VARCHAR(100);
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS business_verified BOOLEAN DEFAULT FALSE;
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS service_areas TEXT[]; -- Geographic areas they serve
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS business_hours JSONB; -- Operating hours

-- Add service-specific fields to listings table
ALTER TABLE listings ADD COLUMN IF NOT EXISTS service_type VARCHAR(50); -- 'one_time', 'recurring', 'project_based'
ALTER TABLE listings ADD COLUMN IF NOT EXISTS min_duration DECIMAL(6,2); -- Minimum service duration
ALTER TABLE listings ADD COLUMN IF NOT EXISTS max_duration DECIMAL(6,2); -- Maximum service duration
ALTER TABLE listings ADD COLUMN IF NOT EXISTS service_radius INTEGER; -- Service radius in kilometers
ALTER TABLE listings ADD COLUMN IF NOT EXISTS requires_license BOOLEAN DEFAULT FALSE;
ALTER TABLE listings ADD COLUMN IF NOT EXISTS insurance_required BOOLEAN DEFAULT FALSE;
ALTER TABLE listings ADD COLUMN IF NOT EXISTS equipment_provided BOOLEAN DEFAULT FALSE;
ALTER TABLE listings ADD COLUMN IF NOT EXISTS materials_included BOOLEAN DEFAULT FALSE;

-- Add constraints for new fields
ALTER TABLE profiles ADD CONSTRAINT IF NOT EXISTS valid_business_type 
    CHECK (business_type IS NULL OR business_type IN ('individual', 'small_business', 'enterprise'));

ALTER TABLE listings ADD CONSTRAINT IF NOT EXISTS valid_service_type 
    CHECK (service_type IS NULL OR service_type IN ('one_time', 'recurring', 'project_based'));

ALTER TABLE listings ADD CONSTRAINT IF NOT EXISTS valid_min_duration 
    CHECK (min_duration IS NULL OR min_duration > 0);

ALTER TABLE listings ADD CONSTRAINT IF NOT EXISTS valid_max_duration 
    CHECK (max_duration IS NULL OR max_duration > 0);

ALTER TABLE listings ADD CONSTRAINT IF NOT EXISTS valid_service_radius 
    CHECK (service_radius IS NULL OR service_radius > 0);

-- Create business services table for complex service offerings
CREATE TABLE IF NOT EXISTS business_services (
    id SERIAL PRIMARY KEY,
    business_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    service_name VARCHAR(255) NOT NULL,
    category VARCHAR(100) NOT NULL,
    description TEXT NOT NULL,
    pricing_model VARCHAR(50) NOT NULL, -- 'hourly', 'fixed', 'project', 'negotiable'
    base_price DECIMAL(10,2),
    currency VARCHAR(10) DEFAULT 'NGN',
    service_areas TEXT[],
    availability_schedule JSONB,
    requirements TEXT[],
    certifications TEXT[],
    portfolio_images TEXT[],
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),

    CONSTRAINT valid_pricing_model CHECK (pricing_model IN ('hourly', 'fixed', 'project', 'negotiable')),
    CONSTRAINT valid_base_price CHECK (base_price IS NULL OR base_price >= 0)
);

-- Create service requests table for businesses to post service needs
CREATE TABLE IF NOT EXISTS service_requests (
    id SERIAL PRIMARY KEY,
    requester_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    title VARCHAR(255) NOT NULL,
    description TEXT NOT NULL,
    category VARCHAR(100) NOT NULL,
    budget_min DECIMAL(10,2),
    budget_max DECIMAL(10,2),
    currency VARCHAR(10) DEFAULT 'NGN',
    deadline DATE,
    location VARCHAR(255),
    requirements TEXT[],
    preferred_providers UUID[], -- Array of preferred business IDs
    status VARCHAR(50) DEFAULT 'open', -- 'open', 'in_progress', 'completed', 'cancelled'
    selected_provider_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),

    CONSTRAINT valid_status CHECK (status IN ('open', 'in_progress', 'completed', 'cancelled')),
    CONSTRAINT valid_budget CHECK (budget_min IS NULL OR budget_max IS NULL OR budget_min <= budget_max)
);

-- Create service proposals table for providers to respond to requests
CREATE TABLE IF NOT EXISTS service_proposals (
    id SERIAL PRIMARY KEY,
    request_id INTEGER NOT NULL REFERENCES service_requests(id) ON DELETE CASCADE,
    provider_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    proposal_text TEXT NOT NULL,
    quoted_price DECIMAL(10,2),
    estimated_duration VARCHAR(100),
    delivery_date DATE,
    terms_conditions TEXT,
    status VARCHAR(50) DEFAULT 'pending', -- 'pending', 'accepted', 'rejected', 'withdrawn'
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),

    CONSTRAINT valid_proposal_status CHECK (status IN ('pending', 'accepted', 'rejected', 'withdrawn')),
    CONSTRAINT valid_quoted_price CHECK (quoted_price IS NULL OR quoted_price >= 0),
    UNIQUE(request_id, provider_id) -- One proposal per provider per request
);

-- Add indexes for performance
CREATE INDEX IF NOT EXISTS idx_profiles_business_type ON profiles(business_type);
CREATE INDEX IF NOT EXISTS idx_profiles_business_verified ON profiles(business_verified);
CREATE INDEX IF NOT EXISTS idx_business_services_business_id ON business_services(business_id);
CREATE INDEX IF NOT EXISTS idx_business_services_category ON business_services(category);
CREATE INDEX IF NOT EXISTS idx_business_services_active ON business_services(is_active);
CREATE INDEX IF NOT EXISTS idx_service_requests_requester ON service_requests(requester_id);
CREATE INDEX IF NOT EXISTS idx_service_requests_status ON service_requests(status);
CREATE INDEX IF NOT EXISTS idx_service_requests_category ON service_requests(category);
CREATE INDEX IF NOT EXISTS idx_service_proposals_request ON service_proposals(request_id);
CREATE INDEX IF NOT EXISTS idx_service_proposals_provider ON service_proposals(provider_id);
CREATE INDEX IF NOT EXISTS idx_service_proposals_status ON service_proposals(status);

-- Add triggers for updated_at
CREATE TRIGGER IF NOT EXISTS update_business_services_updated_at 
    BEFORE UPDATE ON business_services 
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER IF NOT EXISTS update_service_requests_updated_at 
    BEFORE UPDATE ON service_requests 
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER IF NOT EXISTS update_service_proposals_updated_at 
    BEFORE UPDATE ON service_proposals 
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- Add RLS policies
ALTER TABLE business_services ENABLE ROW LEVEL SECURITY;
ALTER TABLE service_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE service_proposals ENABLE ROW LEVEL SECURITY;

-- Business services policies
CREATE POLICY "Anyone can view active business services" ON business_services 
    FOR SELECT USING (is_active = true OR business_id = auth.uid());
CREATE POLICY "Businesses can manage own services" ON business_services 
    FOR ALL USING (auth.uid() = business_id);

-- Service requests policies
CREATE POLICY "Anyone can view open service requests" ON service_requests 
    FOR SELECT USING (status = 'open' OR requester_id = auth.uid());
CREATE POLICY "Users can create service requests" ON service_requests 
    FOR INSERT WITH CHECK (auth.uid() = requester_id);
CREATE POLICY "Users can update own service requests" ON service_requests 
    FOR UPDATE USING (auth.uid() = requester_id);

-- Service proposals policies
CREATE POLICY "Users can view proposals for their requests or their own proposals" ON service_proposals 
    FOR SELECT USING (
        provider_id = auth.uid() OR 
        EXISTS (SELECT 1 FROM service_requests WHERE id = request_id AND requester_id = auth.uid())
    );
CREATE POLICY "Users can create proposals" ON service_proposals 
    FOR INSERT WITH CHECK (auth.uid() = provider_id);
CREATE POLICY "Users can update own proposals" ON service_proposals 
    FOR UPDATE USING (auth.uid() = provider_id);