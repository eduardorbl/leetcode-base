
// ============================================================================
// Example: Simple Sum
// ----------------------------------------------------------------------------
// Reads two integers from stdin and prints their sum to stdout.
// This demonstrates the input/output convention for the test runner.
// ============================================================================

#include <iostream>

int main() {
    // Fast IO setup (recommended for competitive programming)
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);

    int a, b;
    std::cin >> a >> b;
    std::cout << (a + b) << '\n';
    return 0;
}