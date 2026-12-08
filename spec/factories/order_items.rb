FactoryBot.define do
  factory :order_item do
    association :order
    association :product
    product_name { product.name }
    price { product.price }
    quantity { 2 }
  end
end
