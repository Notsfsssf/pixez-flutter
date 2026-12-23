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

import 'package:fluent_ui/fluent_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/fluent/page/picture/illust_lighting_page.dart';

class PictureListPage extends ConsumerStatefulWidget {
  final Illusts illusts;
  final List<Illusts> illustsList;
  final String? heroString;
  final String? lightingStoreTag;

  const PictureListPage({
    Key? key,
    required this.illusts,
    required this.illustsList,
    this.heroString,
    this.lightingStoreTag,
  }) : super(key: key);

  @override
  ConsumerState<PictureListPage> createState() => _PictureListPageState();
}

class _PictureListPageState extends ConsumerState<PictureListPage> {
  late PageController _pageController;
  late int nowPosition;
  double screenWidth = 0;

  @override
  void initState() {
    nowPosition = widget.illustsList.indexOf(widget.illusts);
    _pageController = PageController(initialPage: nowPosition);
    super.initState();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        screenWidth = constraints.maxWidth / 2;
        return Stack(
          children: [
            PageView.builder(
              controller: _pageController,
              physics: NeverScrollableScrollPhysics(),
              itemBuilder: (BuildContext context, int index) {
                if (index == widget.illustsList.length &&
                    widget.lightingStoreTag != null) {
                  return PictureListNextPage(
                    lightingStoreTag: widget.lightingStoreTag!,
                  );
                }
                final f = widget.illustsList[index];
                String? tag = nowPosition == index ? widget.heroString : null;
                return IllustLightingPage(
                  id: f.id,
                  heroString: tag,
                  illusts: f,
                );
              },
              itemCount: widget.illustsList.length + 1,
            ),
            Container(
              margin: EdgeInsets.all(24),
              child: GestureDetector(
                onHorizontalDragEnd: (DragEndDetails detail) {
                  final pixelsPerSecond = detail.velocity.pixelsPerSecond;
                  if (pixelsPerSecond.dy.abs() > pixelsPerSecond.dx.abs())
                    return;
                  if (pixelsPerSecond.dx.abs() > screenWidth) {
                    int result = nowPosition;
                    if (pixelsPerSecond.dx < 0)
                      result++;
                    else
                      result--;
                    _pageController.animateToPage(
                      result,
                      duration: Duration(milliseconds: 200),
                      curve: Curves.easeInOut,
                    );
                    if (result >= widget.illustsList.length) {
                      result = widget.illustsList.length - 1;
                    }
                    if (result < 0) result = 0;
                    setState(() {
                      nowPosition = result;
                    });
                  }
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class PictureListNextPage extends ConsumerStatefulWidget {
  final String lightingStoreTag;
  const PictureListNextPage({super.key, required this.lightingStoreTag});

  @override
  ConsumerState<PictureListNextPage> createState() =>
      _PictureListNextPageState();
}

class _PictureListNextPageState extends ConsumerState<PictureListNextPage> {
  bool? loadResult;

  LightingStore get _lightingStore =>
      ref.read(lightingStoreProvider(widget.lightingStoreTag).notifier);

  @override
  void initState() {
    super.initState();
    _maybeFetch(true);
  }

  _maybeFetch(bool firstIn) async {
    if (_lightingStore.nextUrl == null) return;
    try {
      if (!firstIn) {
        setState(() {
          loadResult = null;
        });
      }
      final result = await _lightingStore.fetchNext();
      if (mounted) {
        setState(() {
          loadResult = result;
        });
      }
    } catch (e) {}
  }

  @override
  Widget build(BuildContext context) {
    if (_lightingStore.nextUrl == null) {
      return ScaffoldPage(
        header: PageHeader(),
        content: Center(child: Text("No More")),
      );
    }
    if (loadResult == false) {
      return ScaffoldPage(
        header: PageHeader(),
        content: Container(
          child: Center(
            child: Column(
              children: [
                Text("Load Failed"),
                HyperlinkButton(
                  onPressed: () {
                    _maybeFetch(false);
                  },
                  child: Text("Retry"),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return ScaffoldPage(content: Center(child: ProgressRing()));
  }
}
