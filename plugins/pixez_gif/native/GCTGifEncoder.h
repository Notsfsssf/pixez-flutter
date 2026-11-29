/*
 * Copyright (c) 2015 waynejo
 *
 * Permission is hereby granted, free of charge, to any person obtaining a copy of
 * this software and associated documentation files (the "Software"), to deal in
 * the Software without restriction, including without limitation the rights to
 * use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of
 * the Software, and to permit persons to whom the Software is furnished to do so,
 * subject to the following conditions:
 *
 * The above copyright notice and this permission notice shall be included in all
 * copies or substantial portions of the Software.
 *
 * THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
 * IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS
 * FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
 * COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER
 * IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN
 * CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
 */

#pragma once

#include <vector>
#include "BaseGifEncoder.h"

class GCTGifEncoder : private BaseGifEncoder
{
	struct FrameInfo {
		std::vector<uint32_t> pixels;
		int32_t delayMs;
	};

	static const int32_t MAX_STACK_SIZE = 4096;
	static const int32_t BYTE_NUM = 256;

	FILE* fp = nullptr;
	std::vector<FrameInfo> images;

	void buildColorTable(Cube cubes[256]);

	void writeHeader(Cube* cubes);
	bool writeLSD();
	void writeGCT(Cube* cubes);
	bool writeContents(uint8_t* pixels, uint16_t delay, const EncodeRect& encodingRect);
	bool writeNetscapeExt();
	bool writeGraphicControlExt(uint16_t delay);
	bool writeFrame(uint8_t* pixels, const EncodeRect& encodingRect);
	bool writeBitmapData(uint8_t* pixels, const EncodeRect& encodingRect);
public:
	~GCTGifEncoder();

	bool init(uint16_t width, uint16_t height, const char* fileName);
	bool finish();
	void encodeFrame(const uint32_t* pixels, int32_t delayMs);
};
