//! Business rules: bill calculation, coupons and the order status workflow.
//! Kept free of I/O so it can be unit-tested.

use serde::Serialize;

use crate::models::Coupon;

pub const DELIVERY_FEE: f64 = 100.0;
pub const FREE_DELIVERY_ABOVE: f64 = 2500.0;
pub const TAX_RATE: f64 = 0.05; // 5% GST
pub const DELIVERY_TRAVEL_MINS: i64 = 20;
pub const WALLETS: [(&str, &str); 4] = [
    ("EasyPaisa", "0300-1234567"),
    ("JazzCash", "0321-7654321"),
    ("NayaPay", "0345-9876543"),
    ("Bank Transfer", "PK36 SCBL 0000 0011 2233 4455"),
];

#[derive(Debug, Serialize, PartialEq)]
pub struct Bill {
    pub subtotal: f64,
    pub discount: f64,
    pub delivery_fee: f64,
    pub tax: f64,
    pub total: f64,
}

fn round2(v: f64) -> f64 {
    (v * 100.0).round() / 100.0
}

/// Returns the discount a coupon gives on `subtotal`, or an error message
/// explaining why it can't be applied.
pub fn coupon_discount(coupon: &Coupon, subtotal: f64) -> Result<f64, String> {
    if !coupon.is_active {
        return Err("This coupon is no longer active".into());
    }
    if subtotal < coupon.min_order {
        return Err(format!(
            "Add items worth Rs. {:.0} more to use {}",
            coupon.min_order - subtotal,
            coupon.code
        ));
    }
    let mut d = match coupon.discount_type.as_str() {
        "percent" => subtotal * coupon.value / 100.0,
        _ => coupon.value,
    };
    if let Some(max) = coupon.max_discount {
        d = d.min(max);
    }
    Ok(round2(d.min(subtotal)))
}

pub fn compute_bill(subtotal: f64, discount: f64, is_delivery: bool) -> Bill {
    let delivery_fee = if is_delivery && subtotal < FREE_DELIVERY_ABOVE {
        DELIVERY_FEE
    } else {
        0.0
    };
    let taxable = (subtotal - discount).max(0.0);
    let tax = round2(taxable * TAX_RATE);
    Bill {
        subtotal: round2(subtotal),
        discount: round2(discount),
        delivery_fee,
        tax,
        total: round2(taxable + tax + delivery_fee),
    }
}

/// Estimated minutes until the customer gets the food.
pub fn estimate_minutes(max_prep: i64, total_qty: i64, is_delivery: bool) -> i64 {
    let batch_overhead = ((total_qty - 1).max(0) / 3) * 2; // +2 min per 3 extra items
    max_prep + batch_overhead + if is_delivery { DELIVERY_TRAVEL_MINS } else { 5 }
}

// ---------- Order status workflow ----------
pub const STATUSES: [&str; 7] = [
    "pending",
    "confirmed",
    "preparing",
    "ready",
    "out_for_delivery",
    "delivered",
    "cancelled",
];

/// Whether `from -> to` is a legal transition.
pub fn can_transition(from: &str, to: &str, is_delivery: bool) -> bool {
    match (from, to) {
        ("pending", "confirmed") | ("pending", "cancelled") => true,
        ("confirmed", "preparing") | ("confirmed", "cancelled") => true,
        ("preparing", "ready") => true,
        ("ready", "out_for_delivery") => is_delivery,
        ("ready", "delivered") => !is_delivery, // picked up
        ("out_for_delivery", "delivered") => true,
        _ => false,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn coupon(kind: &str, value: f64, min: f64, max: Option<f64>) -> Coupon {
        Coupon {
            code: "TEST".into(),
            description: String::new(),
            discount_type: kind.into(),
            value,
            min_order: min,
            max_discount: max,
            is_active: true,
        }
    }

    #[test]
    fn percent_coupon_is_capped() {
        let c = coupon("percent", 20.0, 0.0, Some(500.0));
        assert_eq!(coupon_discount(&c, 1000.0), Ok(200.0));
        assert_eq!(coupon_discount(&c, 5000.0), Ok(500.0));
    }

    #[test]
    fn coupon_min_order_enforced() {
        let c = coupon("flat", 150.0, 1500.0, None);
        assert!(coupon_discount(&c, 1000.0).is_err());
        assert_eq!(coupon_discount(&c, 1500.0), Ok(150.0));
    }

    #[test]
    fn bill_with_delivery_and_tax() {
        let b = compute_bill(1000.0, 100.0, true);
        assert_eq!(b.delivery_fee, 100.0);
        assert_eq!(b.tax, 45.0);
        assert_eq!(b.total, 1045.0);
    }

    #[test]
    fn free_delivery_over_threshold() {
        let b = compute_bill(3000.0, 0.0, true);
        assert_eq!(b.delivery_fee, 0.0);
        let pickup = compute_bill(500.0, 0.0, false);
        assert_eq!(pickup.delivery_fee, 0.0);
    }

    #[test]
    fn status_workflow() {
        assert!(can_transition("pending", "confirmed", true));
        assert!(can_transition("ready", "out_for_delivery", true));
        assert!(!can_transition("ready", "out_for_delivery", false));
        assert!(can_transition("ready", "delivered", false));
        assert!(!can_transition("delivered", "pending", true));
        assert!(!can_transition("preparing", "cancelled", true));
    }

    #[test]
    fn estimate_includes_travel() {
        assert_eq!(estimate_minutes(15, 1, true), 35);
        assert_eq!(estimate_minutes(15, 7, false), 24);
    }
}
