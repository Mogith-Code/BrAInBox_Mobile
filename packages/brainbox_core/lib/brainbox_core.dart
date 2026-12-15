/// Shared code for the BrAInBox student app and admin portal.
///
/// Import this one file in the apps:
/// ```dart
/// import 'package:brainbox_core/brainbox_core.dart';
/// ```
library;

// Config
export 'config/env.dart';
export 'config/firebase_setup.dart';

// API
export 'api/api_client.dart';
export 'api/api_exception.dart';
export 'api/auth_interceptor.dart';
export 'api/job_poller.dart';
export 'api/network_status.dart';

// Auth
export 'auth/current_user_provider.dart';

// Models
export 'models/ai_job.dart';
export 'models/app_user.dart';
export 'models/community_post.dart';
export 'models/concept.dart';
export 'models/mcq_option.dart';
export 'models/mistake.dart';
export 'models/note.dart';
export 'models/question.dart';
export 'models/recommendation.dart';
export 'models/topic.dart';
export 'models/unit.dart';
export 'models/visual.dart';

// Theme
export 'theme/app_colors.dart';
export 'theme/app_spacing.dart';
export 'theme/app_text_colors.dart';
export 'theme/app_theme.dart';
export 'theme/app_typography.dart';
export 'theme/brand_assets.dart';

// Widgets
export 'widgets/ai_badge.dart';
export 'widgets/ai_error_state.dart';
export 'widgets/ai_generating_loader.dart';
export 'widgets/app_chip.dart';
export 'widgets/app_button.dart';
export 'widgets/app_logo.dart';
export 'widgets/app_text_field.dart';
export 'widgets/brand_app_bar_title.dart';
export 'widgets/dashed_border.dart';
export 'widgets/day_chips.dart';
export 'widgets/empty_state.dart';
export 'widgets/error_banner.dart';
export 'widgets/feature_placeholder.dart';
export 'widgets/firebase_status_banner.dart';
export 'widgets/form_helpers.dart';
export 'widgets/google_sign_in_button.dart';
export 'widgets/labeled_slider.dart';
export 'widgets/loading_overlay.dart';
export 'widgets/mastery_ring.dart';
export 'widgets/mcq_option_tile.dart';
export 'widgets/otp_code_field.dart';
export 'widgets/password_strength_meter.dart';
export 'widgets/phone_field.dart';
export 'widgets/pill_selector.dart';
export 'widgets/selectable_card.dart';
export 'widgets/soft_icon_button.dart';
export 'widgets/stat_tile.dart';
export 'widgets/status_dot_pill.dart';
export 'widgets/step_progress_header.dart';
export 'widgets/topic_card.dart';
export 'widgets/unit_mastery_row.dart';
export 'widgets/exam_year_picker.dart';
export 'widgets/offline_banner.dart';

// Utils
export 'utils/error_messages.dart';
export 'utils/firebase_error_mapper.dart';
export 'utils/formatters.dart';
export 'utils/password_strength.dart';
export 'utils/validators.dart';
