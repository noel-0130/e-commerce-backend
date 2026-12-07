FactoryBot.define do
  factory :order do
    customer_name { "Juan Dela Cruz" }
    customer_email { "juan@example.com" }
    shipping_address { "Ormoc City, Leyte" }
    total_amount { 3000.00 }
  end
end
