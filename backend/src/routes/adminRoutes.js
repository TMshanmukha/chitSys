import { Router } from 'express';
import {
  getAuditLogs,
  getDashboardOverview,
  getReportsAnalytics,
  getAdminCommissionsAndProfile,
  recordCommissionWithdrawal,
  updateAdminProfile,
  updateAdminPassword,
  getAgentsDailyPerformance,
  getPendingDuesAndAdvances,
  recordAdminAdvance,
  settleAdminAdvance,
  getCompanySettings,
  updateCompanySettings,
} from '../controllers/adminController.js';
import { listGroups, createGroup, updateGroup, getGroupDetails, completeGroup, toggleGroupStatus, deleteGroup } from '../controllers/groupController.js';
import { listMembers, createMember, updateMember, enrollMemberInGroup, getMemberPassbook } from '../controllers/memberController.js';
import { listAgents, createAgent, updateAgent, toggleAgentStatus, assignAgentToGroup } from '../controllers/agentController.js';
import { listCollections, recordCollection, getCollectionSummary, getAdminCollectionTasks } from '../controllers/collectionController.js';
import { listAuctions, conductAuction, updateAuctionPayout, getAuctionSummary, getSchemeAuctionBreakdown } from '../controllers/auctionController.js';
import { getRouteTrackingOverview, logAgentStopActivity, populateRouteStopsFromMembers } from '../controllers/trackingController.js';
import { listDaySubmissionsForAdmin, approveAndCloseDaySubmission, unlockDaySubmissionForAdmin, remindAgentUnsubmittedShift } from '../controllers/daySubmissionController.js';
import { requireAuth } from '../middleware/authMiddleware.js';
import { requireBusiness } from '../middleware/businessMiddleware.js';
import { requireRole } from '../middleware/roleMiddleware.js';
import { sensitiveActionRateLimiter } from '../middleware/rateLimiter.js';
import { userResponseCache } from '../middleware/responseCache.js';
import { listLeaves, createLeave, reviewLeave, listCoverageHistory } from '../controllers/leaveController.js';
import {
  listCollectionEditRequestsForAdmin,
  approveCollectionEditRequest,
  rejectCollectionEditRequest,
} from '../controllers/collectionEditController.js';
import { listHolidays, declareHoliday, deleteHoliday } from '../controllers/holidayController.js';

const router = Router();

// Apply auth, strict ChitFund business isolation, and admin-only role guard
router.use(requireAuth);
router.use(requireBusiness('CHITFUND'));
router.use(requireRole('SUPER_ADMIN', 'ADMIN'));
router.use(userResponseCache(60000));

// Dashboard Overview, Audit & Reports
router.get('/overview', getDashboardOverview);
router.get('/summary', getDashboardOverview);
router.get('/audit-logs', getAuditLogs);
router.get('/reports', getReportsAnalytics);

// Admin Commissions, Inflows / Payments Got & Personal Profile
router.get('/commissions', getAdminCommissionsAndProfile);
router.post('/commissions/withdraw', recordCommissionWithdrawal);
router.put('/profile', updateAdminProfile);
router.put('/security/password', sensitiveActionRateLimiter, updateAdminPassword);

// Company & Government Holidays Management
router.get('/holidays', listHolidays);
router.post('/holidays', declareHoliday);
router.delete('/holidays/:id', deleteHoliday);


// Chit Groups Management (Daily Chit Route, Monthly Auction Chit, Monthly Double Chit)
router.get('/groups', listGroups);
router.post('/groups', createGroup);
router.get('/groups/:id', getGroupDetails);
router.put('/groups/:id', updateGroup);
router.put('/groups/:id/status', toggleGroupStatus);
router.post('/groups/:id/complete', completeGroup);
router.delete('/groups/:id', deleteGroup);
router.get('/chit-groups', listGroups);
router.post('/chit-groups', createGroup);
router.get('/chit-groups/:id', getGroupDetails);
router.put('/chit-groups/:id', updateGroup);
router.put('/chit-groups/:id/status', toggleGroupStatus);
router.post('/chit-groups/:id/complete', completeGroup);
router.delete('/chit-groups/:id', deleteGroup);

// Members Management & Passbook / Statement of Account
router.get('/members', listMembers);
router.post('/members', createMember);
router.put('/members/:id', updateMember);
router.post('/members/enroll', enrollMemberInGroup);
router.get('/members/:id/passbook', getMemberPassbook);

// Collection Agents & User Management
router.get('/agents', listAgents);
router.post('/agents', createAgent);
router.put('/agents/:id', updateAgent);
router.put('/agents/:id/status', toggleAgentStatus);
router.post('/agents/assign', assignAgentToGroup);

router.get('/users', listAgents);
router.post('/users', createAgent);
router.put('/users/:id', updateAgent);
router.put('/users/:id/status', toggleAgentStatus);

// Collections Management
router.get('/collections', listCollections);
router.post('/collections', recordCollection);
router.get('/collections/summary', getCollectionSummary);
router.get('/collections/tasks', getAdminCollectionTasks);

// Pending Dues & Admin Advances Management (Deficit Tracking & Recovery)
router.get('/pending-dues', getPendingDuesAndAdvances);
router.post('/pending-dues/add-amount', recordAdminAdvance);
router.post('/pending-dues/recover', settleAdminAdvance);

// Auctions & Dividends Management (ChitBase Monthly & Double Chit Auctions)
router.get('/auctions', listAuctions);
router.post('/auctions', conductAuction);
router.put('/auctions/:id/payout', updateAuctionPayout);
router.get('/auctions/summary', getAuctionSummary);
router.get('/auctions/scheme/:groupId/breakdown', getSchemeAuctionBreakdown);
router.get('/auctions/breakdown/:groupId', getSchemeAuctionBreakdown);

// Route & Agent Tracking (2D Visual Route Map & Daily Performance Ledger)
router.get('/tracking/overview', getRouteTrackingOverview);
router.get('/tracking/agents-daily', getAgentsDailyPerformance);
router.get('/agents/daily-performance', getAgentsDailyPerformance);
router.post('/tracking/populate', populateRouteStopsFromMembers);
router.post('/tracking/log-activity', logAgentStopActivity);

// Agent Day Submissions, Cash Counting & Day Closing Approvals
router.get('/day-submissions', listDaySubmissionsForAdmin);
router.post('/day-submissions/:id/approve', approveAndCloseDaySubmission);
router.post('/day-submissions/:id/unlock', unlockDaySubmissionForAdmin);
router.post('/day-submissions/remind', remindAgentUnsubmittedShift);

// Collection Edit Requests & Corrections Flow (Admin Approval)
router.get('/collection-edits', listCollectionEditRequestsForAdmin);
router.put('/collection-edits/:id/approve', approveCollectionEditRequest);
router.put('/collection-edits/:id/reject', rejectCollectionEditRequest);

router.get('/leaves', listLeaves);
router.post('/leaves', createLeave);
router.get('/leaves/coverage-history', listCoverageHistory);
router.put('/leaves/:id/review', reviewLeave);

router.get('/settings', getCompanySettings);
router.put('/settings', updateCompanySettings);

export default router;
