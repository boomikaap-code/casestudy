-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Create tables in order of dependencies
CREATE TABLE AGENT (
    AgentID UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    FirstName VARCHAR(50) NOT NULL,
    LastName VARCHAR(50) NOT NULL,
    ContactDetails VARCHAR(100) NOT NULL,
    CommissionStructure VARCHAR(100) NOT NULL,
    LicenseNumber VARCHAR(50) UNIQUE NOT NULL,
    CreatedAt TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UpdatedAt TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE CLIENT (
    ClientID UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    FirstName VARCHAR(50) NOT NULL,
    LastName VARCHAR(50) NOT NULL,
    Email VARCHAR(100) UNIQUE NOT NULL,
    PhoneNumber VARCHAR(20) NOT NULL,
    IsBuyer BOOLEAN NOT NULL DEFAULT FALSE,
    IsSeller BOOLEAN NOT NULL DEFAULT FALSE,
    CreatedAt TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UpdatedAt TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_client_type CHECK (IsBuyer OR IsSeller)
);

CREATE TABLE PROPERTY (
    PropertyID UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    Address VARCHAR(100) NOT NULL,
    City VARCHAR(50) NOT NULL,
    State VARCHAR(50) NOT NULL,
    ZipCode VARCHAR(20) NOT NULL,
    ListingPrice DECIMAL(12, 2) NOT NULL,
    ListingStatus VARCHAR(20) NOT NULL 
        CHECK (ListingStatus IN ('Available', 'Pending', 'Sold', 'Withdrawn')),
    DateListed DATE NOT NULL,
    AgentID UUID NOT NULL REFERENCES AGENT(AgentID),
    CreatedAt TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UpdatedAt TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE SERVICE_PROVIDER (
    ProviderID UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    CompanyName VARCHAR(100) NOT NULL,
    ServiceType VARCHAR(50) NOT NULL,
    PhoneNumber VARCHAR(20) NOT NULL,
    CreatedAt TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UpdatedAt TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE PROPERTY_VIEWING (
    ViewingID UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    ViewingDate TIMESTAMP WITH TIME ZONE NOT NULL,
    FeedbackNotes TEXT,
    PropertyID UUID NOT NULL REFERENCES PROPERTY(PropertyID),
    ClientID UUID NOT NULL REFERENCES CLIENT(ClientID),
    AgentID UUID NOT NULL REFERENCES AGENT(AgentID),
    CreatedAt TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE TRANSACTION (
    TransactionID UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    SalePrice DECIMAL(12, 2) NOT NULL,
    ClosingDate DATE,
    TransactionStatus VARCHAR(20) NOT NULL 
        CHECK (TransactionStatus IN ('Pending', 'Completed', 'Cancelled')),
    PropertyID UUID NOT NULL REFERENCES PROPERTY(PropertyID),
    BuyerID UUID NOT NULL REFERENCES CLIENT(ClientID),
    SellerID UUID NOT NULL REFERENCES CLIENT(ClientID),
    AgentID UUID NOT NULL REFERENCES AGENT(AgentID),
    CreatedAt TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UpdatedAt TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_buyer_seller CHECK (BuyerID <> SellerID)
);

CREATE TABLE PROPERTY_MAINTENANCE (
    MaintenanceID UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    Description TEXT NOT NULL,
    Cost DECIMAL(10, 2),
    DateRequested DATE NOT NULL,
    DateCompleted DATE,
    PropertyID UUID NOT NULL REFERENCES PROPERTY(PropertyID),
    ProviderID UUID REFERENCES SERVICE_PROVIDER(ProviderID),
    CreatedAt TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UpdatedAt TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE CONTRACT (
    ContractID UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    DocumentType VARCHAR(50) NOT NULL,
    FileLocation VARCHAR(255) NOT NULL,
    DateSigned DATE,
    TransactionID UUID NOT NULL REFERENCES TRANSACTION(TransactionID),
    CreatedAt TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE CLIENT_PREFERENCES (
    PreferenceID UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    MinPrice DECIMAL(12, 2),
    MaxPrice DECIMAL(12, 2),
    Bedrooms INT,
    MinSqft INT,
    ClientID UUID UNIQUE NOT NULL REFERENCES CLIENT(ClientID),
    CreatedAt TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UpdatedAt TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE CAMPAIGN (
    CampaignID UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    CampaignName VARCHAR(100) NOT NULL,
    Budget DECIMAL(12, 2),
    TargetAudience VARCHAR(100),
    CreatedAt TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UpdatedAt TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE LEAD (
    LeadID UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    Source VARCHAR(50) NOT NULL,
    DateReceived DATE NOT NULL,
    LeadStatus VARCHAR(20) NOT NULL 
        CHECK (LeadStatus IN ('New', 'Contacted', 'Qualified', 'Converted', 'Unqualified')),
    ClientID UUID REFERENCES CLIENT(ClientID),
    CampaignID UUID REFERENCES CAMPAIGN(CampaignID),
    CreatedAt TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UpdatedAt TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Create indexes for performance
CREATE INDEX idx_property_agent ON PROPERTY(AgentID);
CREATE INDEX idx_property_status ON PROPERTY(ListingStatus);
CREATE INDEX idx_viewing_property ON PROPERTY_VIEWING(PropertyID);
CREATE INDEX idx_viewing_client ON PROPERTY_VIEWING(ClientID);
CREATE INDEX idx_transaction_property ON TRANSACTION(PropertyID);
CREATE INDEX idx_transaction_buyer ON TRANSACTION(BuyerID);
CREATE INDEX idx_transaction_seller ON TRANSACTION(SellerID);
CREATE INDEX idx_maintenance_property ON PROPERTY_MAINTENANCE(PropertyID);
CREATE INDEX idx_lead_client ON LEAD(ClientID);
CREATE INDEX idx_lead_campaign ON LEAD(CampaignID);

-- Create function for updating timestamps
CREATE OR REPLACE FUNCTION update_timestamp()
RETURNS TRIGGER AS $$
BEGIN
    NEW.UpdatedAt = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Create triggers for timestamp updates
DO $$
DECLARE
    t record;
BEGIN
    FOR t IN 
        SELECT table_name FROM information_schema.tables 
        WHERE table_schema = 'public' AND table_name IN (
            'agent', 'client', 'property', 'service_provider', 
            'property_maintenance', 'transaction', 'client_preferences', 
            'campaign', 'lead'
        )
    LOOP
        EXECUTE format('CREATE TRIGGER update_%s_timestamp
            BEFORE UPDATE ON %I
            FOR EACH ROW EXECUTE FUNCTION update_timestamp()',
            t.table_name, t.table_name);
    END LOOP;
END;
$$ LANGUAGE plpgsql;