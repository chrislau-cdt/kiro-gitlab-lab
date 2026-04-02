export interface Hotel {
  hotelId: string;
  name: string;
  location: string;
  pricePerNight: number;
  availableRooms: number;
  rating: number;
}

export interface Reservation {
  reservationId: string;
  hotelId: string;
  guestName: string;
  checkIn: string;
  checkOut: string;
  isCancelled: boolean;
  createdAt: string;
  updatedAt: string;
}

export interface CreateReservationRequest {
  hotelId: string;
  guestName: string;
  checkIn: string;
  checkOut: string;
}
