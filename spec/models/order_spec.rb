require "rails_helper"

RSpec.describe Order, type: :model do
  describe "validations" do
    it "is valid with valid attributes" do
      expect(build(:order)).to be_valid
    end

    it "is invalid without a customer name" do
      order = build(:order, customer_name: nil)

      expect(order).not_to be_valid
    end
  end
end
