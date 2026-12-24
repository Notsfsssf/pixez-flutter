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

import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/page/saucenao/sauce_store.dart';

class SauceNaoPage extends ConsumerStatefulWidget {
  final String? path;

  const SauceNaoPage({Key? key, this.path}) : super(key: key);

  @override
  _SauceNaoPageState createState() => _SauceNaoPageState();
}

class _SauceNaoPageState extends ConsumerState<SauceNaoPage> {
  @override
  void initState() {
    super.initState();
    if (widget.path != null) {
      Future.microtask(() {
        if (mounted) {
          ref
              .read(sauceStoreProvider.notifier)
              .findImage(context: context, path: widget.path);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final sauceState = ref.watch(sauceStoreProvider);
    ref.listen(sauceStoreProvider.select((s) => s.results), (previous, next) {
      if (next.isNotEmpty) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => PageView(
              children: next
                  .map((element) => IllustLightingPage(id: element))
                  .toList(),
            ),
          ),
        );
      }
    });
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        child: Icon(Icons.add_photo_alternate),
        backgroundColor: Theme.of(context).colorScheme.secondary,
        onPressed: () {
          ref.read(sauceStoreProvider.notifier).findImage(context: context);
        },
      ),
      appBar: AppBar(title: Icon(Icons.dashboard)),
      body: Container(
        child: ListView(
          children: <Widget>[
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16.0),
                child: Center(child: Text('SauceNAO')),
              ),
            ),
            Builder(
              builder: (_) {
                if (sauceState.notStart) {
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Text(widget.path ?? ""),
                    ),
                  );
                }
                return InkWell(
                  child: Card(
                    child: sauceState.results.isNotEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(8.0),
                            child: Text(
                              I18n.of(context).tap_to_show_results(
                                sauceState.results.length.toString(),
                              ),
                            ),
                          )
                        : Container(
                            child: Image.asset('assets/images/nine.jpg'),
                          ),
                  ),
                  onTap: () {
                    if (sauceState.results.isNotEmpty) {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => PageView(
                            children: sauceState.results
                                .map(
                                  (element) => IllustLightingPage(id: element),
                                )
                                .toList(),
                          ),
                        ),
                      );
                    }
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
