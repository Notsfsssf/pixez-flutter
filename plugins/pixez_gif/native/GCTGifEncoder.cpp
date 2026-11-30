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

#include <algorithm>
#include <stdio.h>
#include <stdint.h>
#include <string.h>
#include <vector>
#include "BaseGifEncoder.h"
#include "GCTGifEncoder.h"
#include "BitWritingBlock.h"
#if defined(_WIN32)
#include <filesystem>
#endif

using namespace std;

GCTGifEncoder::~GCTGifEncoder() {
	if (fp != NULL) {
		fclose(fp);
	}
}

bool GCTGifEncoder::init(uint16_t width, uint16_t height, const char* fileName) {
	if (fp != NULL || width == 0 || height == 0 || uint32_t(width) * height > INT32_MAX) {
		return false;
	}
#if defined(_WIN32)
	fp = _wfopen(std::filesystem::u8path(fileName).c_str(), L"wb");
#else
	fp = fopen(fileName, "wb");
#endif
	if (NULL == fp) {
		return false;
	}
	this->width = width;
	this->height = height;
	return true;
}

bool GCTGifEncoder::finish() {
	if (fp == NULL || images.empty()) {
		return false;
	}
	Cube cubes[256] = {};
	buildColorTable(cubes);
	writeHeader(cubes);

	const EncodeRect imageRect = {0, 0, width, height};
	int64_t ptsMs = 0;
	int64_t writtenCs = 0;
	for (auto& frame : images) {
		ptsMs += std::max<int32_t>(0, frame.delayMs);
		const int64_t targetCs = (ptsMs + 5) / 10;
		const int64_t deltaCs = std::clamp<int64_t>(targetCs - writtenCs, 0, UINT16_MAX);
		writtenCs += deltaCs;
		reduceColor(cubes, 255, frame.pixels.data());
		writeContents(
			reinterpret_cast<uint8_t*>(frame.pixels.data()),
			static_cast<uint16_t>(deltaCs),
			imageRect
		);
	}
	images.clear();

	uint8_t gifFileTerminator = 0x3B;
	fwrite(&gifFileTerminator, 1, 1, fp);
	bool wroteFile = ferror(fp) == 0;
	int closeResult = fclose(fp);
	fp = NULL;
	return wroteFile && closeResult == 0;
}

void GCTGifEncoder::buildColorTable(Cube cubes[256]) {
	std::vector<uint32_t> allPixels;
	allPixels.reserve(size_t(width) * height * images.size());
	for (const auto& frame : images) {
		allPixels.insert(allPixels.end(), frame.pixels.begin(), frame.pixels.end());
	}
	computeColorTable(allPixels.data(), cubes, static_cast<uint32_t>(allPixels.size()));
}

void GCTGifEncoder::writeHeader(Cube* cubes)
{
	fwrite("GIF89a", 6, 1, fp);
	writeLSD();
	writeGCT(cubes);
	writeNetscapeExt();
}

bool GCTGifEncoder::writeLSD()
{
	// logical screen size
	fwrite(&width, 2, 1, fp);
	fwrite(&height, 2, 1, fp);

	// packed fields
	uint8_t gctFlag = 1; // 1 : global color table flag
	uint8_t colorResolution = 8; // only 8 bit
	uint8_t oderedFlag = 0;
	uint8_t gctSize = 7;
	uint8_t packed = (gctFlag << 7) | ((colorResolution - 1) << 4) | (oderedFlag << 3) | gctSize;
	fwrite(&packed, 1, 1, fp);

	uint8_t backgroundColorIndex = 0xFF;
	fwrite(&backgroundColorIndex, 1, 1, fp);

	uint8_t aspectRatio = 0;
	fwrite(&aspectRatio, 1, 1, fp);

	return true;
}

void GCTGifEncoder::writeGCT(Cube* cubes)  {
	uint8_t colorTable[256][3];
	for (int32_t idx = 0; idx < 256; ++idx, ++cubes) {
		colorTable[idx][0] = cubes->color[0];
		colorTable[idx][1] = cubes->color[1];
		colorTable[idx][2] = cubes->color[2];
	}
	fwrite(colorTable, 256 * 3, 1, fp);
}

bool GCTGifEncoder::writeContents(uint8_t* pixels, uint16_t delay, const EncodeRect& encodingRect)
{
	writeGraphicControlExt(delay);
	writeFrame(pixels, encodingRect);

	return true;
}

bool GCTGifEncoder::writeNetscapeExt()
{
	//                                   code extCode,                                                            size,       loop count, end
	const uint8_t netscapeExt[] = {0x21, 0xFF, 0x0B, 'N', 'E', 'T', 'S', 'C', 'A', 'P', 'E', '2', '.', '0', 0x03, 0x01, 0x00, 0x00, 0x00};
	fwrite(netscapeExt, sizeof(netscapeExt), 1, fp);
	return true;
}

bool GCTGifEncoder::writeGraphicControlExt(uint16_t delay)
{
	uint8_t disposalMethod = 2; // dispose
	uint8_t userInputFlag = 0; // User input is not expected.
	uint8_t transparencyFlag = 1; // Transparent Index is given.

	uint8_t packed = (disposalMethod << 2) | (userInputFlag << 1) | transparencyFlag;
	//                                                     size, packed, delay(2), transIndex, terminator
	const uint8_t graphicControlExt[] = {0x21, 0xF9, 0x04, packed, (uint8_t)(delay & 0xFF), (uint8_t)(delay >> 8), 0xFF, 0x00};
	fwrite(graphicControlExt, sizeof(graphicControlExt), 1, fp);
	return true;
}

bool GCTGifEncoder::writeFrame(uint8_t* pixels, const EncodeRect& encodingRect)
{
	uint8_t code = 0x2C;
	fwrite(&code, 1, 1, fp);
	uint16_t ix = encodingRect.x;
	uint16_t iy = encodingRect.y;
	uint16_t iw = encodingRect.width;
	uint16_t ih = encodingRect.height;
	uint8_t localColorTableFlag = 0;
	uint8_t interlaceFlag = 0;
	uint8_t sortFlag = 0;
	uint8_t sizeOfLocalColorTable = 7;
	uint8_t packed = (localColorTableFlag << 7) | (interlaceFlag << 6) | (sortFlag << 5) | sizeOfLocalColorTable;
	fwrite(&ix, 2, 1, fp);
	fwrite(&iy, 2, 1, fp);
	fwrite(&iw, 2, 1, fp);
	fwrite(&ih, 2, 1, fp);
	fwrite(&packed, 1, 1, fp);

	writeBitmapData(pixels, encodingRect);
	return true;
}

bool GCTGifEncoder::writeBitmapData(uint8_t* pixels, const EncodeRect& encodingRect)
{
	uint8_t* endPixels = pixels + (encodingRect.y + encodingRect.height - 1) * width + encodingRect.x + encodingRect.width;
	uint8_t dataSize = 8;
	uint32_t codeSize = dataSize + 1;
	uint32_t codeMask = (1 << codeSize) - 1;
	BitWritingBlock writingBlock;
	fwrite(&dataSize, 1, 1, fp);

	vector<uint16_t> lzwInfoHolder;
	lzwInfoHolder.resize(MAX_STACK_SIZE * BYTE_NUM);
	uint16_t* lzwInfos = &lzwInfoHolder[0];

	pixels = pixels + width * encodingRect.y + encodingRect.x;
	uint8_t* rowStart = pixels;
	uint32_t clearCode = 1 << dataSize;
	writingBlock.writeBits(clearCode, codeSize);
	uint32_t infoNum = clearCode + 2;
	uint16_t current = *pixels;
	uint8_t endOfImageData = 0;

	++pixels;
	if (encodingRect.width <= pixels - rowStart) {
		rowStart = rowStart + width;
		pixels = rowStart;
	}

	uint16_t* next;
	while (endPixels > pixels) {
		next = &lzwInfos[current * BYTE_NUM + *pixels];
		if (0 == *next || *next >= MAX_STACK_SIZE) {
			writingBlock.writeBits(current, codeSize);

			*next = infoNum;
			if (infoNum < MAX_STACK_SIZE) {
				++infoNum;
			} else {
				writingBlock.writeBits(clearCode, codeSize);
				infoNum = clearCode + 2;
				codeSize = dataSize + 1;
				codeMask = (1 << codeSize) - 1;
				memset(lzwInfos, 0, MAX_STACK_SIZE * BYTE_NUM * sizeof(uint16_t));
			}
			if (codeMask < infoNum - 1 && infoNum < MAX_STACK_SIZE) {
				++codeSize;
				codeMask = (1 << codeSize) - 1;
			}
			if (endPixels <= pixels) {
				break;
			}
			current = *pixels;
		} else {
			current = *next;
		}
		++pixels;
		if (encodingRect.width <= pixels - rowStart) {
			rowStart = rowStart + width;
			pixels = rowStart;
		}
	}
	writingBlock.writeBits(current, codeSize);
	writingBlock.toFile(fp);
	fwrite(&endOfImageData, 1, 1, fp);

	return true;
}

void GCTGifEncoder::encodeFrame(const uint32_t* pixels, int32_t delayMs) {
	images.push_back({std::vector<uint32_t>(pixels, pixels + size_t(width) * height), delayMs});
}
