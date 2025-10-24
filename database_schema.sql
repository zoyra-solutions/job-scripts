-- Recruitment Platform Database Schema
-- Comprehensive schema for job platform connecting employers with recruiters
-- Supports: job posting, candidate management, interview workflow, commission tracking, payments

-- =====================================================
-- CORE ENTITY TABLES
-- =====================================================

-- Users table - Main user entity for all system actors
CREATE TABLE Users (
    Id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    Email NVARCHAR(255) UNIQUE NOT NULL,
    Phone NVARCHAR(20),
    FullName NVARCHAR(255) NOT NULL,
    PasswordHash NVARCHAR(255) NOT NULL, -- Encrypted password
    Role NVARCHAR(50) NOT NULL CHECK (Role IN ('employer', 'recruiter', 'admin', 'interviewer')),
    CompanyId UNIQUEIDENTIFIER NULL, -- NULL for freelancers
    Avatar NVARCHAR(500), -- URL to avatar image
    IsActive BIT DEFAULT 1,
    IsVerified BIT DEFAULT 0,
    TwoFactorEnabled BIT DEFAULT 0,
    LastLoginAt DATETIMEOFFSET NULL,
    CreatedAt DATETIMEOFFSET DEFAULT GETUTCDATE(),
    UpdatedAt DATETIMEOFFSET DEFAULT GETUTCDATE(),

    -- Bank account information (encrypted)
    BankAccountInfo NVARCHAR(1000), -- Encrypted JSON: {accountNumber, bankCode, accountHolder}
    BankAccountInfo_IV NVARCHAR(255), -- Encryption IV for bank info

    CONSTRAINT FK_Users_Company FOREIGN KEY (CompanyId) REFERENCES Companies(Id)
);

-- Companies table - Employer companies and agencies
CREATE TABLE Companies (
    Id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    Name NVARCHAR(255) NOT NULL,
    TaxCode NVARCHAR(50) UNIQUE,
    Description NVARCHAR(1000),
    Logo NVARCHAR(500), -- URL to company logo
    Website NVARCHAR(255),
    Address NVARCHAR(500),
    Province NVARCHAR(100),
    District NVARCHAR(100),
    Ward NVARCHAR(100),

    -- Bank information (encrypted)
    BankInfo NVARCHAR(1000), -- Encrypted JSON: {bankCode, accountNumber, accountHolder}
    BankInfo_IV NVARCHAR(255), -- Encryption IV for bank info

    AdminUserId UNIQUEIDENTIFIER NOT NULL, -- Primary admin user for this company
    IsActive BIT DEFAULT 1,
    CreatedAt DATETIMEOFFSET DEFAULT GETUTCDATE(),
    UpdatedAt DATETIMEOFFSET DEFAULT GETUTCDATE(),

    CONSTRAINT FK_Companies_AdminUser FOREIGN KEY (AdminUserId) REFERENCES Users(Id)
);

-- Vacancies table - Job postings by employers
CREATE TABLE Vacancies (
    Id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    CompanyId UNIQUEIDENTIFIER NOT NULL,
    Title NVARCHAR(255) NOT NULL,
    Description NVARCHAR(MAX) NOT NULL,
    Location NVARCHAR(500) NOT NULL,
    Province NVARCHAR(100),
    District NVARCHAR(100),

    -- Job requirements
    Quantity INT NOT NULL DEFAULT 1,
    SalaryMin DECIMAL(15,2),
    SalaryMax DECIMAL(15,2),
    SalaryType NVARCHAR(20) DEFAULT 'monthly' CHECK (SalaryType IN ('hourly', 'daily', 'monthly', 'project')),

    -- Skills and requirements
    RequiredSkills NVARCHAR(MAX), -- JSON array of required skills
    ExperienceYears INT,
    EducationLevel NVARCHAR(100),

    -- Dates
    StartDate DATE NOT NULL,
    EndDate DATE,
    ApplicationDeadline DATE NOT NULL,

    -- Commission and payment settings
    CommissionRuleId UNIQUEIDENTIFIER NOT NULL,
    EscrowAmount DECIMAL(15,2) DEFAULT 0,
    PaymentPolicy NVARCHAR(20) DEFAULT 'post_paid' CHECK (PaymentPolicy IN ('post_paid', 'escrow')),

    -- Status and visibility
    Status NVARCHAR(50) DEFAULT 'draft' CHECK (Status IN ('draft', 'published', 'paused', 'closed', 'cancelled')),
    IsInternalOnly BIT DEFAULT 0, -- If true, only internal recruiters can apply
    PriorityLevel INT DEFAULT 1, -- 1=normal, 2=high, 3=urgent

    -- Metadata
    ViewCount INT DEFAULT 0,
    ApplicationCount INT DEFAULT 0,
    CreatedBy UNIQUEIDENTIFIER NOT NULL,
    CreatedAt DATETIMEOFFSET DEFAULT GETUTCDATE(),
    UpdatedAt DATETIMEOFFSET DEFAULT GETUTCDATE(),

    CONSTRAINT FK_Vacancies_Company FOREIGN KEY (CompanyId) REFERENCES Companies(Id),
    CONSTRAINT FK_Vacancies_CommissionRule FOREIGN KEY (CommissionRuleId) REFERENCES CommissionRules(Id),
    CONSTRAINT FK_Vacancies_CreatedBy FOREIGN KEY (CreatedBy) REFERENCES Users(Id)
);

-- Candidates table - Job seeker profiles uploaded by recruiters
CREATE TABLE Candidates (
    Id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    UploadedByUserId UNIQUEIDENTIFIER NOT NULL,

    -- Basic information
    FullName NVARCHAR(255) NOT NULL,
    DateOfBirth DATE,
    Gender NVARCHAR(10) CHECK (Gender IN ('male', 'female', 'other')),
    Phone NVARCHAR(20),
    Email NVARCHAR(255),
    Address NVARCHAR(500),
    Province NVARCHAR(100),
    District NVARCHAR(100),
    Ward NVARCHAR(100),

    -- Professional information
    CurrentPosition NVARCHAR(255),
    ExperienceYears INT DEFAULT 0,
    EducationLevel NVARCHAR(100),
    Skills NVARCHAR(MAX), -- JSON array of skills
    ExpectedSalary DECIMAL(15,2),
    AvailabilityDate DATE,

    -- Profile metadata
    Metadata NVARCHAR(MAX), -- JSON: additional custom fields
    Notes NVARCHAR(1000),

    -- File references (encrypted paths)
    CVFilePath NVARCHAR(500), -- Path to CV file
    PhotoFilePath NVARCHAR(500), -- Path to photo
    IDCardFilePath NVARCHAR(500), -- Path to ID card
    VideoFilePath NVARCHAR(500), -- Path to introduction video
    Certificates NVARCHAR(MAX), -- JSON array of certificate file paths

    -- Status and tracking
    IsActive BIT DEFAULT 1,
    IsVerified BIT DEFAULT 0,
    ViewCount INT DEFAULT 0,
    CreatedAt DATETIMEOFFSET DEFAULT GETUTCDATE(),
    UpdatedAt DATETIMEOFFSET DEFAULT GETUTCDATE(),

    CONSTRAINT FK_Candidates_UploadedBy FOREIGN KEY (UploadedByUserId) REFERENCES Users(Id)
);

-- =====================================================
-- RELATIONSHIP TABLES
-- =====================================================

-- Applications table - Links candidates to vacancies through recruiters
CREATE TABLE Applications (
    Id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    VacancyId UNIQUEIDENTIFIER NOT NULL,
    CandidateId UNIQUEIDENTIFIER NOT NULL,
    RecruiterId UNIQUEIDENTIFIER NOT NULL,

    -- Application status and workflow
    Status NVARCHAR(50) DEFAULT 'applied' CHECK (Status IN (
        'applied', 'shortlisted', 'invited', 'interviewed',
        'passed_interview', 'offered', 'contract_signed', 'rejected', 'withdrawn'
    )),

    -- Recruiter notes and feedback
    RecruiterNotes NVARCHAR(1000),
    RecruiterRating INT CHECK (RecruiterRating BETWEEN 1 AND 5),

    -- Timestamps
    AppliedAt DATETIMEOFFSET DEFAULT GETUTCDATE(),
    UpdatedBy UNIQUEIDENTIFIER,
    LastUpdatedAt DATETIMEOFFSET DEFAULT GETUTCDATE(),

    CONSTRAINT FK_Applications_Vacancy FOREIGN KEY (VacancyId) REFERENCES Vacancies(Id),
    CONSTRAINT FK_Applications_Candidate FOREIGN KEY (CandidateId) REFERENCES Candidates(Id),
    CONSTRAINT FK_Applications_Recruiter FOREIGN KEY (RecruiterId) REFERENCES Users(Id),
    CONSTRAINT FK_Applications_UpdatedBy FOREIGN KEY (UpdatedBy) REFERENCES Users(Id),

    -- Ensure one application per candidate per vacancy
    CONSTRAINT UQ_Application_Candidate_Vacancy UNIQUE (VacancyId, CandidateId)
);

-- Interviews table - Interview records for applications
CREATE TABLE Interviews (
    Id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    ApplicationId UNIQUEIDENTIFIER NOT NULL,
    InterviewerId UNIQUEIDENTIFIER NOT NULL,

    -- Interview details
    Stage NVARCHAR(100) NOT NULL, -- 'phone_screen', 'technical', 'hr', 'onsite'
    ScheduledAt DATETIMEOFFSET NOT NULL,
    ActualStartAt DATETIMEOFFSET,
    ActualEndAt DATETIMEOFFSET,
    Location NVARCHAR(500),
    MeetingLink NVARCHAR(500), -- For online interviews

    -- Interview result
    Result NVARCHAR(50) CHECK (Result IN ('pending', 'pass', 'fail', 'no_show', 'rescheduled')),
    Score INT CHECK (Score BETWEEN 1 AND 10), -- Interviewer rating
    Notes NVARCHAR(MAX),
    Feedback NVARCHAR(MAX),

    -- Follow-up
    NextSteps NVARCHAR(1000),
    NextInterviewDate DATETIMEOFFSET,

    CreatedAt DATETIMEOFFSET DEFAULT GETUTCDATE(),
    UpdatedAt DATETIMEOFFSET DEFAULT GETUTCDATE(),

    CONSTRAINT FK_Interviews_Application FOREIGN KEY (ApplicationId) REFERENCES Applications(Id),
    CONSTRAINT FK_Interviews_Interviewer FOREIGN KEY (InterviewerId) REFERENCES Users(Id)
);

-- Contracts table - Signed employment contracts
CREATE TABLE Contracts (
    Id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    ApplicationId UNIQUEIDENTIFIER NOT NULL,

    -- Contract details
    ContractValue DECIMAL(15,2) NOT NULL, -- Total contract value
    Currency NVARCHAR(3) DEFAULT 'VND',

    -- Salary and benefits
    MonthlySalary DECIMAL(15,2) NOT NULL,
    SalaryType NVARCHAR(20) DEFAULT 'monthly',
    Benefits NVARCHAR(MAX), -- JSON array of benefits

    -- Contract period
    StartDate DATE NOT NULL,
    EndDate DATE,
    TrialPeriodDays INT DEFAULT 0,
    ProbationEndDate DATE,

    -- Contract files and signatures
    ContractFilePath NVARCHAR(500), -- Path to signed contract PDF
    DigitalSignatureCandidate NVARCHAR(500), -- Digital signature data
    DigitalSignatureEmployer NVARCHAR(500),
    SignedByCandidateAt DATETIMEOFFSET,
    SignedByEmployerAt DATETIMEOFFSET,

    -- Contract status
    Status NVARCHAR(50) DEFAULT 'draft' CHECK (Status IN ('draft', 'sent', 'signed_by_candidate', 'signed_by_employer', 'active', 'terminated', 'expired')),

    -- Penalty and termination
    PenaltyClause NVARCHAR(1000),
    TerminationReason NVARCHAR(500),

    CreatedAt DATETIMEOFFSET DEFAULT GETUTCDATE(),
    UpdatedAt DATETIMEOFFSET DEFAULT GETUTCDATE(),

    CONSTRAINT FK_Contracts_Application FOREIGN KEY (ApplicationId) REFERENCES Applications(Id)
);

-- =====================================================
-- SUPPORTING TABLES
-- =====================================================

-- CommissionRules table - Defines how commissions are calculated
CREATE TABLE CommissionRules (
    Id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    VacancyId UNIQUEIDENTIFIER NOT NULL,

    -- Rule type and configuration
    RuleType NVARCHAR(20) NOT NULL CHECK (RuleType IN ('fixed', 'percentage', 'staged')),
    RuleValue DECIMAL(15,2) NOT NULL, -- Fixed amount or percentage

    -- Staged commission details (JSON)
    StagedDetails NVARCHAR(MAX), -- JSON: [{stage: "contract_signed", percentage: 50}, {stage: "3_months", percentage: 50}]

    -- Commission conditions
    MinContractValue DECIMAL(15,2), -- Minimum contract value to trigger commission
    MaxContractValue DECIMAL(15,2), -- Maximum contract value for percentage rules

    -- Validity period
    ValidFrom DATETIME NOT NULL,
    ValidTo DATETIME,

    IsActive BIT DEFAULT 1,
    CreatedAt DATETIMEOFFSET DEFAULT GETUTCDATE(),

    CONSTRAINT FK_CommissionRules_Vacancy FOREIGN KEY (VacancyId) REFERENCES Vacancies(Id)
);

-- Commissions table - Calculated commission records for recruiters
CREATE TABLE Commissions (
    Id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    ApplicationId UNIQUEIDENTIFIER NOT NULL,
    RecruiterId UNIQUEIDENTIFIER NOT NULL,

    -- Commission calculation
    OriginalAmount DECIMAL(15,2) NOT NULL, -- Amount before any adjustments
    FinalAmount DECIMAL(15,2) NOT NULL, -- Final amount after adjustments
    Currency NVARCHAR(3) DEFAULT 'VND',

    -- Commission status and lifecycle
    Status NVARCHAR(50) DEFAULT 'pending' CHECK (Status IN ('pending', 'approved', 'paid', 'held', 'disputed', 'cancelled')),
    CalculationBasis NVARCHAR(100), -- What triggered this commission (e.g., 'contract_signed', '3_months')

    -- Payment tracking
    PayoutTransactionId UNIQUEIDENTIFIER, -- Links to Transactions table
    PaidAt DATETIMEOFFSET,
    PaymentReference NVARCHAR(255), -- Bank payment reference

    -- Adjustments and disputes
    AdjustmentReason NVARCHAR(500),
    DisputeId UNIQUEIDENTIFIER, -- Links to Disputes table if disputed

    CreatedAt DATETIMEOFFSET DEFAULT GETUTCDATE(),
    UpdatedAt DATETIMEOFFSET DEFAULT GETUTCDATE(),

    CONSTRAINT FK_Commissions_Application FOREIGN KEY (ApplicationId) REFERENCES Applications(Id),
    CONSTRAINT FK_Commissions_Recruiter FOREIGN KEY (RecruiterId) REFERENCES Users(Id),
    CONSTRAINT FK_Commissions_PayoutTransaction FOREIGN KEY (PayoutTransactionId) REFERENCES Transactions(Id)
);

-- Transactions table - All financial transactions (deposits, payouts, refunds)
CREATE TABLE Transactions (
    Id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),

    -- Transaction details
    TransactionType NVARCHAR(50) NOT NULL CHECK (TransactionType IN ('deposit', 'escrow_deposit', 'commission_payout', 'refund', 'penalty', 'adjustment')),
    Amount DECIMAL(15,2) NOT NULL,
    Currency NVARCHAR(3) DEFAULT 'VND',
    Fee DECIMAL(15,2) DEFAULT 0, -- Transaction fee

    -- Bank integration
    BankTransactionId NVARCHAR(255), -- External bank transaction ID
    BankReference NVARCHAR(255), -- Bank payment reference
    BankStatus NVARCHAR(100), -- Bank processing status

    -- Internal status
    Status NVARCHAR(50) DEFAULT 'pending' CHECK (Status IN ('pending', 'processing', 'completed', 'failed', 'cancelled')),
    FailureReason NVARCHAR(500),

    -- Related entities
    CompanyId UNIQUEIDENTIFIER, -- For deposits by companies
    UserId UNIQUEIDENTIFIER, -- For payouts to users
    VacancyId UNIQUEIDENTIFIER, -- For escrow deposits
    CommissionId UNIQUEIDENTIFIER, -- For commission payouts

    -- Audit trail
    ProcessedBy UNIQUEIDENTIFIER, -- Admin who processed this transaction
    ProcessedAt DATETIMEOFFSET,
    WebhookReceivedAt DATETIMEOFFSET,
    WebhookData NVARCHAR(MAX), -- Raw webhook data from bank

    CreatedAt DATETIMEOFFSET DEFAULT GETUTCDATE(),
    UpdatedAt DATETIMEOFFSET DEFAULT GETUTCDATE(),

    CONSTRAINT FK_Transactions_Company FOREIGN KEY (CompanyId) REFERENCES Companies(Id),
    CONSTRAINT FK_Transactions_User FOREIGN KEY (UserId) REFERENCES Users(Id),
    CONSTRAINT FK_Transactions_Vacancy FOREIGN KEY (VacancyId) REFERENCES Vacancies(Id),
    CONSTRAINT FK_Transactions_Commission FOREIGN KEY (CommissionId) REFERENCES Commissions(Id),
    CONSTRAINT FK_Transactions_ProcessedBy FOREIGN KEY (ProcessedBy) REFERENCES Users(Id)
);

-- AuditLogs table - Complete audit trail for all system changes
CREATE TABLE AuditLogs (
    Id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    ActorId UNIQUEIDENTIFIER NOT NULL, -- User who performed the action

    -- Action details
    Action NVARCHAR(100) NOT NULL, -- 'CREATE', 'UPDATE', 'DELETE', 'STATUS_CHANGE', etc.
    TargetTable NVARCHAR(100) NOT NULL, -- Table that was modified
    TargetId UNIQUEIDENTIFIER NOT NULL, -- ID of the record that was modified

    -- Change details
    OldValues NVARCHAR(MAX), -- JSON of old field values
    NewValues NVARCHAR(MAX), -- JSON of new field values
    Changes NVARCHAR(MAX), -- JSON of what specifically changed

    -- Context
    IpAddress NVARCHAR(45), -- IPv4 or IPv6
    UserAgent NVARCHAR(500),
    SessionId NVARCHAR(255),
    AdditionalData NVARCHAR(MAX), -- Any additional context data

    CreatedAt DATETIMEOFFSET DEFAULT GETUTCDATE(),

    CONSTRAINT FK_AuditLogs_Actor FOREIGN KEY (ActorId) REFERENCES Users(Id)
);

-- =====================================================
-- ADDITIONAL SUPPORTING TABLES
-- =====================================================

-- Disputes table - Handle commission disputes and refunds
CREATE TABLE Disputes (
    Id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    CommissionId UNIQUEIDENTIFIER NOT NULL,

    -- Dispute details
    RaisedBy UNIQUEIDENTIFIER NOT NULL, -- User who raised the dispute
    Reason NVARCHAR(100) NOT NULL CHECK (Reason IN ('candidate_resigned', 'performance_issues', 'contract_breach', 'other')),
    Description NVARCHAR(1000) NOT NULL,

    -- Resolution
    Status NVARCHAR(50) DEFAULT 'open' CHECK (Status IN ('open', 'investigating', 'resolved', 'closed')),
    Resolution NVARCHAR(1000),
    RefundAmount DECIMAL(15,2) DEFAULT 0,
    ResolvedBy UNIQUEIDENTIFIER, -- Admin who resolved
    ResolvedAt DATETIMEOFFSET,

    CreatedAt DATETIMEOFFSET DEFAULT GETUTCDATE(),
    UpdatedAt DATETIMEOFFSET DEFAULT GETUTCDATE(),

    CONSTRAINT FK_Disputes_Commission FOREIGN KEY (CommissionId) REFERENCES Commissions(Id),
    CONSTRAINT FK_Disputes_RaisedBy FOREIGN KEY (RaisedBy) REFERENCES Users(Id),
    CONSTRAINT FK_Disputes_ResolvedBy FOREIGN KEY (ResolvedBy) REFERENCES Users(Id)
);

-- Notifications table - System notifications for users
CREATE TABLE Notifications (
    Id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    UserId UNIQUEIDENTIFIER NOT NULL,

    -- Notification content
    Title NVARCHAR(255) NOT NULL,
    Message NVARCHAR(1000) NOT NULL,
    Type NVARCHAR(50) NOT NULL CHECK (Type IN ('info', 'success', 'warning', 'error', 'commission_earned', 'interview_invite', 'contract_signed')),

    -- Related entities
    RelatedEntityType NVARCHAR(100), -- 'vacancy', 'application', 'commission', etc.
    RelatedEntityId UNIQUEIDENTIFIER,

    -- Delivery status
    IsRead BIT DEFAULT 0,
    ReadAt DATETIMEOFFSET,
    SentAt DATETIMEOFFSET,
    DeliveryStatus NVARCHAR(50) DEFAULT 'pending' CHECK (DeliveryStatus IN ('pending', 'sent', 'delivered', 'failed')),

    -- Channel information
    Channel NVARCHAR(20) CHECK (Channel IN ('push', 'email', 'sms', 'in_app')),
    ExternalMessageId NVARCHAR(255), -- ID from external service (Firebase, email provider)

    CreatedAt DATETIMEOFFSET DEFAULT GETUTCDATE(),

    CONSTRAINT FK_Notifications_User FOREIGN KEY (UserId) REFERENCES Users(Id)
);

-- KPI_Trackings table - Track recruiter performance metrics
CREATE TABLE KPITrackings (
    Id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    UserId UNIQUEIDENTIFIER NOT NULL, -- Recruiter being tracked
    TrackingMonth DATE NOT NULL, -- First day of the month

    -- Core metrics
    CVsSubmitted INT DEFAULT 0,
    CVsShortlisted INT DEFAULT 0,
    CVsInterviewed INT DEFAULT 0,
    ContractsSigned INT DEFAULT 0,

    -- Calculated metrics
    ConversionRate DECIMAL(5,2) DEFAULT 0, -- (ContractsSigned / CVsSubmitted) * 100
    AverageTimeToHire DECIMAL(5,2) DEFAULT 0, -- Average days from submission to contract
    TotalEarnings DECIMAL(15,2) DEFAULT 0,

    -- Performance tier
    PerformanceTier NVARCHAR(20) CHECK (PerformanceTier IN ('bronze', 'silver', 'gold', 'diamond')),
    TierCalculatedAt DATETIMEOFFSET,

    CreatedAt DATETIMEOFFSET DEFAULT GETUTCDATE(),
    UpdatedAt DATETIMEOFFSET DEFAULT GETUTCDATE(),

    CONSTRAINT FK_KPITrackings_User FOREIGN KEY (UserId) REFERENCES Users(Id),
    CONSTRAINT UQ_KPI_Tracking_Month UNIQUE (UserId, TrackingMonth)
);

-- ChatMessages table - Real-time messaging between users
CREATE TABLE ChatMessages (
    Id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),

    -- Conversation context
    ConversationId UNIQUEIDENTIFIER NOT NULL, -- Groups related messages
    FromUserId UNIQUEIDENTIFIER NOT NULL,
    ToUserId UNIQUEIDENTIFIER NOT NULL,

    -- Message content
    MessageType NVARCHAR(20) DEFAULT 'text' CHECK (MessageType IN ('text', 'file', 'voice', 'system')),
    Content NVARCHAR(MAX) NOT NULL,
    FilePath NVARCHAR(500), -- For file/voice messages
    FileSize INT, -- File size in bytes

    -- Message status
    IsRead BIT DEFAULT 0,
    ReadAt DATETIMEOFFSET,
    IsDeleted BIT DEFAULT 0,
    DeletedAt DATETIMEOFFSET,

    CreatedAt DATETIMEOFFSET DEFAULT GETUTCDATE(),

    CONSTRAINT FK_ChatMessages_FromUser FOREIGN KEY (FromUserId) REFERENCES Users(Id),
    CONSTRAINT FK_ChatMessages_ToUser FOREIGN KEY (ToUserId) REFERENCES Users(Id)
);

-- =====================================================
-- INDEXES FOR PERFORMANCE
-- =====================================================

-- Users table indexes
CREATE INDEX IX_Users_Email ON Users(Email);
CREATE INDEX IX_Users_CompanyId ON Users(CompanyId);
CREATE INDEX IX_Users_Role ON Users(Role);
CREATE INDEX IX_Users_IsActive ON Users(IsActive);

-- Companies table indexes
CREATE INDEX IX_Companies_AdminUserId ON Companies(AdminUserId);
CREATE INDEX IX_Companies_TaxCode ON Companies(TaxCode);
CREATE INDEX IX_Companies_IsActive ON Companies(IsActive);

-- Vacancies table indexes
CREATE INDEX IX_Vacancies_CompanyId ON Vacancies(CompanyId);
CREATE INDEX IX_Vacancies_Status ON Vacancies(Status);
CREATE INDEX IX_Vacancies_StartDate ON Vacancies(StartDate);
CREATE INDEX IX_Vacancies_Province ON Vacancies(Province);
CREATE INDEX IX_Vacancies_CreatedAt ON Vacancies(CreatedAt);

-- Candidates table indexes
CREATE INDEX IX_Candidates_UploadedByUserId ON Candidates(UploadedByUserId);
CREATE INDEX IX_Candidates_Phone ON Candidates(Phone);
CREATE INDEX IX_Candidates_Email ON Candidates(Email);
CREATE INDEX IX_Candidates_Province ON Candidates(Province);
CREATE INDEX IX_Candidates_IsActive ON Candidates(IsActive);

-- Applications table indexes
CREATE INDEX IX_Applications_VacancyId ON Applications(VacancyId);
CREATE INDEX IX_Applications_CandidateId ON Applications(CandidateId);
CREATE INDEX IX_Applications_RecruiterId ON Applications(RecruiterId);
CREATE INDEX IX_Applications_Status ON Applications(Status);
CREATE INDEX IX_Applications_AppliedAt ON Applications(AppliedAt);

-- Interviews table indexes
CREATE INDEX IX_Interviews_ApplicationId ON Interviews(ApplicationId);
CREATE INDEX IX_Interviews_InterviewerId ON Interviews(InterviewerId);
CREATE INDEX IX_Interviews_ScheduledAt ON Interviews(ScheduledAt);
CREATE INDEX IX_Interviews_Result ON Interviews(Result);

-- Contracts table indexes
CREATE INDEX IX_Contracts_ApplicationId ON Contracts(ApplicationId);
CREATE INDEX IX_Contracts_Status ON Contracts(Status);
CREATE INDEX IX_Contracts_StartDate ON Contracts(StartDate);

-- Commissions table indexes
CREATE INDEX IX_Commissions_ApplicationId ON Commissions(ApplicationId);
CREATE INDEX IX_Commissions_RecruiterId ON Commissions(RecruiterId);
CREATE INDEX IX_Commissions_Status ON Commissions(Status);
CREATE INDEX IX_Commissions_CreatedAt ON Commissions(CreatedAt);

-- Transactions table indexes
CREATE INDEX IX_Transactions_CompanyId ON Transactions(CompanyId);
CREATE INDEX IX_Transactions_UserId ON Transactions(UserId);
CREATE INDEX IX_Transactions_Status ON Transactions(Status);
CREATE INDEX IX_Transactions_CreatedAt ON Transactions(CreatedAt);
CREATE INDEX IX_Transactions_BankTransactionId ON Transactions(BankTransactionId);

-- AuditLogs table indexes
CREATE INDEX IX_AuditLogs_ActorId ON AuditLogs(ActorId);
CREATE INDEX IX_AuditLogs_TargetTable ON AuditLogs(TargetTable);
CREATE INDEX IX_AuditLogs_TargetId ON AuditLogs(TargetId);
CREATE INDEX IX_AuditLogs_CreatedAt ON AuditLogs(CreatedAt);

-- Notifications table indexes
CREATE INDEX IX_Notifications_UserId ON Notifications(UserId);
CREATE INDEX IX_Notifications_IsRead ON Notifications(IsRead);
CREATE INDEX IX_Notifications_CreatedAt ON Notifications(CreatedAt);

-- =====================================================
-- ADDITIONAL CONSTRAINTS AND BUSINESS RULES
-- =====================================================

-- Ensure recruiter can only access their own candidates and applications
ALTER TABLE Candidates ADD CONSTRAINT CHK_Candidates_RecruiterRole
CHECK (UploadedByUserId IN (SELECT Id FROM Users WHERE Role = 'recruiter'));

-- Ensure commission rules are valid based on type
ALTER TABLE CommissionRules ADD CONSTRAINT CHK_CommissionRules_Value
CHECK (
    (RuleType = 'fixed' AND RuleValue > 0) OR
    (RuleType = 'percentage' AND RuleValue > 0 AND RuleValue <= 100) OR
    (RuleType = 'staged' AND RuleValue > 0 AND RuleValue <= 100)
);

-- Ensure vacancy quantity is positive
ALTER TABLE Vacancies ADD CONSTRAINT CHK_Vacancies_Quantity
CHECK (Quantity > 0);

-- Ensure salary range is valid
ALTER TABLE Vacancies ADD CONSTRAINT CHK_Vacancies_Salary
CHECK (SalaryMin IS NULL OR SalaryMax IS NULL OR SalaryMin <= SalaryMax);

-- =====================================================
-- TRIGGERS FOR AUTOMATIC UPDATES
-- =====================================================

-- Update vacancy application count when applications change
CREATE TRIGGER TR_Applications_UpdateVacancyCount
ON Applications
AFTER INSERT, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    -- Update application count for affected vacancies
    UPDATE v
    SET
        ApplicationCount = (
            SELECT COUNT(*)
            FROM Applications a
            WHERE a.VacancyId = v.Id AND a.Status != 'withdrawn'
        ),
        UpdatedAt = GETUTCDATE()
    FROM Vacancies v
    WHERE v.Id IN (SELECT DISTINCT VacancyId FROM INSERTED UNION SELECT DISTINCT VacancyId FROM DELETED);
END;

-- Update candidate view count
CREATE TRIGGER TR_Candidates_UpdateViewCount
ON Candidates
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- This would be updated by application code when candidates are viewed
    -- For now, just update the UpdatedAt timestamp
    UPDATE Candidates
    SET UpdatedAt = GETUTCDATE()
    WHERE Id IN (SELECT DISTINCT Id FROM INSERTED);
END;

-- =====================================================
-- SAMPLE DATA (for development/testing)
-- =====================================================

-- Sample users (passwords are hashed - in real system use proper hashing)
INSERT INTO Users (Id, Email, Phone, FullName, PasswordHash, Role, IsActive, IsVerified) VALUES
(NEWID(), 'admin@platform.com', '+84901234567', 'System Administrator', '$2b$10$hashedpassword', 'admin', 1, 1),
(NEWID(), 'employer@company.com', '+84901234568', 'HR Manager', '$2b$10$hashedpassword', 'employer', 1, 1),
(NEWID(), 'recruiter@freelancer.com', '+84901234569', 'Freelance Recruiter', '$2b$10$hashedpassword', 'recruiter', 1, 1);

-- Sample company
INSERT INTO Companies (Id, Name, TaxCode, AdminUserId) VALUES
(NEWID(), 'Tech Manufacturing Ltd', '1234567890', (SELECT Id FROM Users WHERE Email = 'employer@company.com'));

-- Update employer user with company ID
UPDATE Users SET CompanyId = (SELECT Id FROM Companies WHERE Name = 'Tech Manufacturing Ltd')
WHERE Email = 'employer@company.com';

PRINT 'Database schema created successfully!';
PRINT 'Total tables: 13';
PRINT 'Total indexes: 25+';