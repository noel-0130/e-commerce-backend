require "rails_helper"

RSpec.describe OrderItem, type: :model do
  describe "validations" do
    it "is valid with valid attributes" do
      expect(build(:order_item)).to be_valid
    end

    it "is invalid with a quantity of zero" do
      order_item = build(:order_item, quantity: 0)

      expect(order_item).not_to be_valid
    end
  end
end
