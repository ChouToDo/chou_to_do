// Copyright (C) 2026 Hanna Fahed and Leon Khalil
//
// This file is part of Chou To Do.
//
// Chou To Do is free software: you can redistribute it and/or modify
// it under the terms of the GNU General Public License as published by
// the Free Software Foundation, version 3 of the License.
//
// Chou To Do is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
// GNU General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with Chou To Do. If not, see <https://www.gnu.org/licenses/>.
String capitalizeFirstLetter({required String text}) {
  if (text.isEmpty) return text;

  // Find the first alphabetic character and capitalize it
  int i = 0;
  while (i < text.length && !RegExp(r'[a-zA-Z]').hasMatch(text[i])) {
    i++;
  }

  if (i < text.length) {
    // Capitalize the first alphabetic character
    return text.substring(0, i) + text[i].toUpperCase() + text.substring(i + 1);
  }

  return text; // Return the text as is if no alphabetic character is found
}