#include "runtime_product.h"

namespace RuntimeProduct {

const Descriptor& Active() noexcept {
    static constexpr Descriptor descriptor{
        Kind::BaseGame,
        "FrightWorks: Unmasked",
    };
    return descriptor;
}

} // namespace RuntimeProduct
