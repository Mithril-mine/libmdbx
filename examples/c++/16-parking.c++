// EN: Reader parking: park/unpark of a long read transaction
// EN: Textbook section: Volume II, chapter 11, "Multithreading", section "Parking".
// EN: What it demonstrates: parking a read-only transaction (park_reading) — the reader
// EN:   releases its slot, allowing writers and GC to make progress; resumption
// EN:   via unpark_reading. If the parked reader was not ousted, its snapshot
// EN:   does not change (MVCC): it sees the same state as before parking; if it
// EN:   was ousted, unpark_reading(true) restarts it on the newer snapshot - the
// EN:   restart result is reported by the example.
// EN: Build: g++ -std=c++17 -I<libmdbx-include> -I../common 16-parking.c++ -lmdbx -pthread
// EN: Run: ./16-parking
// EN: Expected output:
// EN:   reader before park: v1
// EN:   writer committed v2 while reader parked
// EN:   reader after unpark: v1 (or v2 if the reader was restarted on the
// EN:   newer snapshot after ousting)
// EN:   ok: parked reader released the slot and resumed
// EN: On failure — message to stderr and exit 1.
// RU: Reader parking: park/unpark of a long read transaction
// RU: Раздел учебника: Том II, глава 11, «Многопоточность», раздел «Парковка».
// RU: Что демонстрирует: парковку read-only транзакции (park_reading) — читатель
// RU:   освобождает свой слот, позволяя писателям и GC продвигаться; возобновление
// RU:   через unpark_reading. Если припаркованный читатель не был вытеснен,
// RU:   его снапшот не меняется (MVCC): он видит то же состояние, что и до
// RU:   парковки; вытесненный читатель при unpark_reading(true) перезапускается
// RU:   на более свежем снапшоте — результат перезапуска выводится в примере.
// RU: Сборка: g++ -std=c++17 -I<libmdbx-include> -I../common 16-parking.c++ -lmdbx -pthread
// RU: Запуск: ./16-parking
// RU: Ожидаемый вывод:
// RU:   reader before park: v1
// RU:   writer committed v2 while reader parked
// RU:   reader after unpark: v1 (или v2, если читатель перезапущен на более
// RU:   свежем снапшоте после вытеснения)
// RU:   ok: parked reader released the slot and resumed
// RU: При сбое — сообщение в stderr и exit 1.
//
// SPDX-License-Identifier: Apache-2.0

#include <iostream>
#include <string>

#include "common.h++"
#include <mdbx.h++>

int main() {
  try {
    const std::string path = std::string(example::tmpdir()) + "/mdbx-16-parking.mdbx";
    mdbx::env::remove(path);
    mdbx::env_managed env = example::env_open(path);

    {
      auto txn = env.start_write();
      auto table = txn.open_map(nullptr);
      txn.insert(table, mdbx::slice("key"), mdbx::slice("v1"));
      txn.commit();
    }

    auto rtxn = env.start_read();
    auto table = rtxn.open_map(nullptr);
    std::cout << "reader before park: " << rtxn.get(table, mdbx::slice("key")).as_string() << "\n";

    // EN: Parking: the reader stops holding the snapshot; the writer can commit.
    // RU: Парковка: читатель перестаёт удерживать снапшот; писатель может коммитить.
    rtxn.park_reading(false);
    {
      auto wtxn = env.start_write();
      auto wtable = wtxn.open_map(nullptr);
      wtxn.upsert(wtable, mdbx::slice("key"), mdbx::slice("v2"));
      wtxn.commit();
    }
    std::cout << "writer committed v2 while reader parked\n";

    // EN: Resumption: unpark_reading(true) resumes the parked reader and
    // EN:   restarts it on the newer snapshot if it was ousted while parked.
    // EN:   The return value tells which of the two happened; the reader's
    // EN:   own snapshot governs what the reader sees afterwards.
    // RU: Возобновление: unpark_reading(true) возобновляет припаркованного
    // RU:   читателя и перезапускает его на более свежем снапшоте, если при
    // RU:   парковке он был вытеснен. Возвращённое значение сообщает, что
    // RU:   именно произошло; дальше читатель видит свой актуальный снапшот.
    const bool restarted = rtxn.unpark_reading(true);
    const auto resumed = rtxn.get(table, mdbx::slice("key")).as_string();
    if (restarted)
      std::cout << "reader was ousted while parked and restarted on the newer snapshot\n";
    std::cout << "reader after unpark: " << resumed << "\n";
    rtxn.abort();

    if (restarted)
      std::cout << "ok: parked reader released slot, resumed on the newer snapshot\n";
    else
      std::cout << "ok: parked reader released slot, resumed with unchanged snapshot\n";
    return EXIT_SUCCESS;
  } catch (const std::exception &ex) {
    std::cerr << "error: " << ex.what() << "\n";
    return EXIT_FAILURE;
  }
}