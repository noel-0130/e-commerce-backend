FactoryBot.define do
  factory :product do
    sequence(:name) { |n| "Product #{n}" }
    description { "Test product" }
    price { 1500.00 }
    stock { 10 }
  end
end
