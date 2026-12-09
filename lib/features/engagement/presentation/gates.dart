import '../../../core/plans/plan_gating.dart';
import '../../plans/domain/add_on.dart';

const engageGate = FeatureRequirement(anyAddOn: AddOnIds.engageOrAbove, title: 'Part of Engage',
    benefit: 'Instant replies, automatic follow-ups and missed-lead alerts so no enquiry goes cold.');
const growGate = FeatureRequirement(anyAddOn: AddOnIds.growOrAbove, title: 'Part of Grow',
    benefit: 'Bring past guests back with birthday wishes, festival offers and referrals.');
const managedGate = FeatureRequirement(anyAddOn: {AddOnIds.managed}, title: 'Part of Managed',
    benefit: 'The TripInStays team calls your leads and runs your campaigns for you.');
