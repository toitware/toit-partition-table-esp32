// Copyright (C) 2026 Toit contributors.
// Use of this source code is governed by a Zero-Clause BSD license that can
// be found in the tests/TESTS_LICENSE file.

import expect show *
import partition-table show *

/**
Tests CSV tables that are valid for the ESP-IDF.

The expected values are the ones of the ESP-IDF tool 'gen_esp32part.py'.
*/
main:
  test-idf-tables
  test-alignment
  test-negative-size
  test-flags
  test-types
  test-long-names
  test-table-offset

check csv/string expected/List --table-offset/int=0x8000:
  table := PartitionTable.decode csv.to-byte-array --table-offset=table-offset
  actual := table.partitions.map: | p/Partition |
    [p.name, p.type, p.subtype, p.offset, p.size, p.flags]
  expect-list-equals expected actual

  // Encode and decode again.
  [table.encode, (table.encode --csv).to-byte-array].do: | encoded/ByteArray |
    expect-equals table.encode (PartitionTable.decode encoded).encode

test-idf-tables:
  // The files partitions_singleapp.csv and partitions_two_ota.csv.
  check """
      # Name,   Type, SubType, Offset,  Size, Flags
      # Note: if you have increased the bootloader size, make sure to update the offsets to avoid overlap
      nvs,      data, nvs,     ,        0x6000,
      phy_init, data, phy,     ,        0x1000,
      factory,  app,  factory, ,        1M,
      """
      [
        ["nvs", 1, 2, 0x9000, 0x6000, 0],
        ["phy_init", 1, 1, 0xf000, 0x1000, 0],
        ["factory", 0, 0, 0x10000, 0x100000, 0],
      ]
  check """
      nvs,      data, nvs,     ,        0x4000,
      otadata,  data, ota,     ,        0x2000,
      phy_init, data, phy,     ,        0x1000,
      factory,  app,  factory, ,        1M,
      ota_0,    app,  ota_0,   ,        1M,
      ota_1,    app,  ota_1,   ,        1024k,
      """
      [
        ["nvs", 1, 2, 0x9000, 0x4000, 0],
        ["otadata", 1, 0, 0xd000, 0x2000, 0],
        ["phy_init", 1, 1, 0xf000, 0x1000, 0],
        ["factory", 0, 0, 0x10000, 0x100000, 0],
        ["ota_0", 0, 0x10, 0x110000, 0x100000, 0],
        ["ota_1", 0, 0x11, 0x210000, 0x100000, 0],
      ]

test-alignment:
  // An app must start at a multiple of 64KB. The bootloader rejects it otherwise.
  check "nvs, data, nvs, 0x9000, 0x4000\nota_0, app, ota_0, , 0x101000\nota_1, app, ota_1, , 1M\nx, data, fat, , 100\ny, data, fat, , 100"
      [
        ["nvs", 1, 2, 0x9000, 0x4000, 0],
        ["ota_0", 0, 0x10, 0x10000, 0x101000, 0],
        ["ota_1", 0, 0x11, 0x120000, 0x100000, 0],
        ["x", 1, 0x81, 0x220000, 100, 0],
        ["y", 1, 0x81, 0x221000, 100, 0],
      ]

test-negative-size:
  // Up to the given offset.
  check "ota_0, app, ota_0, 0x10000, -0x200000\nx, data, fat, , -4M"
      [
        ["ota_0", 0, 0x10, 0x10000, 0x1f0000, 0],
        ["x", 1, 0x81, 0x200000, 0x200000, 0],
      ]
  expect-throw "Malformed CSV line":
    PartitionTable.decode "x, data, fat, 0x20000, -0x10000".to-byte-array

test-flags:
  ["encrypted:readonly", "readonly:encrypted", "encrypted+readonly"].do:
    check "x, data, nvs, 0x9000, 4K, $it" [["x", 1, 2, 0x9000, 0x1000, 3]]

test-types:
  check "a, bootloader, ota, 0X9000, 4K\nb, partition_table, ota, , 4K\nc, data, , , 4k\nd, DATA, esphttpd, , 4096\ne, 0x40, 1, , 4K"
      [
        ["a", 2, 1, 0x9000, 0x1000, 0],
        ["b", 3, 1, 0xa000, 0x1000, 0],
        ["c", 1, 6, 0xb000, 0x1000, 0],
        ["d", 1, 0x80, 0xc000, 0x1000, 0],
        ["e", 0x40, 1, 0xd000, 0x1000, 0],
      ]

test-long-names:
  check "sixteen-letters_, data, nvs, 0x9000, 4K" [["sixteen-letters_", 1, 2, 0x9000, 0x1000, 0]]

test-table-offset:
  check "nvs, data, nvs, , 4K" [["nvs", 1, 2, 0x11000, 0x1000, 0]] --table-offset=0x10000
