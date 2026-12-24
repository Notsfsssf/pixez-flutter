/*
 * Copyright (C) 2020. by perol_notsf, All rights reserved
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful, but WITHOUT ANY
 * WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
 * FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License along with
 * this program. If not, see <http://www.gnu.org/licenses/>.
 *
 */

import 'package:hooks_riverpod/hooks_riverpod.dart';

/// Global provider container shared with the root [ProviderScope].
///
/// Widget code must never use this: read and watch state through
/// `ConsumerWidget`/`HookConsumerWidget` [ref] instead. This container only
/// exists for plain Dart code that has no [Ref], such as the network layer,
/// background services and platform plugin wrappers.
final ProviderContainer appContainer = ProviderContainer();
